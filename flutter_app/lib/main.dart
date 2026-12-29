import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:upgrader/upgrader.dart';
import 'package:vegan_app/helpers/database_helper.dart';
import 'package:vegan_app/widgets/shared/update_dialog.dart';
import 'package:flutter/material.dart';
import 'helpers/first_time_launch.dart';
import 'helpers/preference_helper.dart';
import 'l10n/l10n.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'services/analytics_service.dart';
import 'services/auth_service.dart';
import 'services/b12_reminder_service.dart';
import 'services/deep_link_service.dart';
import 'services/language_service.dart';
import 'services/notification_service.dart';
import 'services/anniversary_service.dart';
import 'services/veganuary_launch.dart';
import 'services/veganuary_reminder_service.dart';
import 'models/veganuary/veganuary_progress.dart';
import 'services/products_of_interest_cache.dart';
import 'services/push_notification_service.dart';
import 'services/subscription_service.dart';
import 'helpers/theme_helper.dart';
import 'themes/app_snack_bar_theme.dart';

/// Global navigator key for showing dialogs from notification handlers
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {

  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind both system bars on every Android version (Android 15+
  // already enforces this; the explicit call aligns older versions).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await dotenv.load(fileName: ".env");
  // Beta tests only: the Veganuary days open one after the other right away
  VeganuaryProgress.unlockRightAway =
      dotenv.env['VEGANUARY_UNLOCK_RIGHT_AWAY'] == 'true';
  // Beta tests only: the Veganuary tab open before its opening date
  VeganuaryLaunch.openRightAway =
      dotenv.env['VEGANUARY_OPEN_RIGHT_AWAY'] == 'true';
  // While the translation is under way: English on phones not in French
  LanguageService.englishEnabled = dotenv.env['ENGLISH_ENABLED'] == 'true';
  await LanguageService.init();
  await VeganuaryLaunch.init();
  await DatabaseHelper.instance.database;
  await DatabaseHelper.instance.cosmeticsDatabase;
  await AuthService.init();

  runApp(const MyApp());

  // Doesn't wait: the link that launched the app comes through the stream
  DeepLinkService.init();

  // Everything below touches the network or a native platform channel
  // (StoreKit/Play Billing, local notifications) and must never block the
  // first frame: a stuck platform-channel call here (e.g. StoreKit replaying
  // an interrupted transaction after an iOS upgrade) would otherwise freeze
  // the app on the native launch screen forever, since runApp() never gets a
  // chance to paint anything on top of it.
  unawaited(_initDeferred());
}

Future<void> _initDeferred() async {
  // First: the screens seen meanwhile wait for it
  await _withTimeout(AnalyticsService.init(), 'AnalyticsService.init');
  await _withTimeout(
    NotificationService().checkLaunchedFromNotification(),
    'NotificationService.checkLaunchedFromNotification',
  );
  await _withTimeout(
    PreferencesHelper.rollRandomAvatarIfEnabled(),
    'rollRandomAvatarIfEnabled',
  );
  await _withTimeout(SubscriptionService.init(), 'SubscriptionService.init');
  await _withTimeout(
    NotificationService().initialize(),
    'NotificationService.initialize',
  );
  // After NotificationService: its Android channel receives the pushes
  await _withTimeout(
    PushNotificationService.init(),
    'PushNotificationService.init',
  );
  await _withTimeout(VeganuaryLaunch.refresh(), 'VeganuaryLaunch.refresh');
  // B12 intakes from a reminder's button while the app was closed: recorded
  // before the reminders are planned again
  await _withTimeout(
    B12ReminderService.applyNotificationIntakes(),
    'B12ReminderService.applyNotificationIntakes',
  );
  // Schedules the B12 reminder again (silent): brings back one the OS
  // dropped, repairs one stuck an hour off by a clock change, plans the
  // biweekly one-shots ahead and moves biweekly reminders set up without a
  // start date (they went off every week) to every other week.
  await _withTimeout(
    B12ReminderService.reschedule(),
    'B12ReminderService.reschedule',
  );

  // Keep the yearly vegan anniversary notification scheduled (silent: never
  // prompts for permission : only reschedules if already granted).
  await _withTimeout(
    AnniversaryService.rescheduleIfNeeded(),
    'AnniversaryService.rescheduleIfNeeded',
  );

  // Plans the next Veganuary morning reminders, if the user turned them on
  // (silent too)
  await _withTimeout(
    VeganuaryReminderService.reschedule(),
    'VeganuaryReminderService.reschedule',
  );
  // And the one for the opening, if asked from the teaser
  await _withTimeout(
    VeganuaryReminderService.rescheduleOpeningReminder(),
    'VeganuaryReminderService.rescheduleOpeningReminder',
  );

  // Pre-load products of interest cache at app startup (when likely to have internet)
  ProductsOfInterestCache.initializeAtStartup();
}

/// Caps a startup step so a hung network/platform-channel call (e.g. a stuck
/// StoreKit transaction queue) can never stall the rest of deferred init —
/// each step still runs even if an earlier one never completes.
Future<void> _withTimeout(Future<void> future, String label) async {
  try {
    await future.timeout(const Duration(seconds: 10));
  } catch (e) {
    debugPrint('Startup step "$label" failed or timed out: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static MyAppState? of(BuildContext context) {
    return context.findAncestorStateOfType<MyAppState>();
  }

  @override
  State<MyApp> createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  ThemeData _currentTheme = ThemeData(
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF15866E)),
    useMaterial3: true,
    fontFamily: 'Karla',
    snackBarTheme: appSnackBarTheme,
  );

  late final Upgrader _upgrader;

  /// Pages seen, for the usage statistics (one for the app's lifetime).
  final _analyticsObserver = AnalyticsRouteObserver();

  /// Closes the keyboard when the app leaves the foreground: switching apps
  /// with it open leaves its inset stuck on iOS once back (layout squeezed
  /// with no keyboard). On hide, not inactive: the Face ID prompt of password
  /// autofill makes the app inactive, and losing the focus there dropped the
  /// filled credentials. iOS only: an Android autofill service can cover the
  /// app with its own activity.
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onHide: () {
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          FocusManager.instance.primaryFocus?.unfocus();
        }
        AnalyticsService.onHide();
      },
      onShow: AnalyticsService.onShow,
    );
    const appcastURL =
        'https://raw.githubusercontent.com/llambrecht/321vegan_appcast/main/appcast.xml';
    _upgrader = Upgrader(
      storeController: UpgraderStoreController(
        onAndroid: () => UpgraderAppcastStore(appcastURL: appcastURL),
        oniOS: () => UpgraderAppcastStore(appcastURL: appcastURL),
      ),
    );
    _updateSystemOverlayStyle();
    _loadTheme();
    // Premium entitlement (bypass / backend status / restored receipt) can
    // resolve after startup. When it does, re-evaluate the seasonal theme so
    // a premium theme provisionally shown as the default now applies — and
    // vice-versa on a confirmed downgrade.
    SubscriptionService.revision.addListener(_loadTheme);
    LanguageService.locale.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    SubscriptionService.revision.removeListener(_loadTheme);
    LanguageService.locale.removeListener(_onLanguageChanged);
    _lifecycleListener.dispose();
    super.dispose();
  }

  /// Rebuilds every page, also what reads the texts without a context
  /// (global `l10n`): it doesn't know the language changed.
  void _onLanguageChanged() {
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    setState(() {});
    (context as Element).visitChildren(rebuild);
    unawaited(_translateNotifications());
  }

  /// The reminders are planned with their text: planned again in the new
  /// language. At startup, [_initDeferred] does it.
  static Future<void> _translateNotifications() async {
    if (!NotificationService.timezoneReady) return;
    await NotificationService().onLanguageChanged();
    await B12ReminderService.reschedule();
    await AnniversaryService.rescheduleIfNeeded();
  }

  Future<void> _loadTheme() async {
    final seasonalTheme = await ThemeHelper.getCurrentTheme();
    if (!mounted) return;
    setState(() {
      _currentTheme = seasonalTheme.toThemeData();
    });
  }

  Future<void> updateTheme() async {
    await _loadTheme();
  }

  /// Fully transparent system bars (app content shows through) with dark
  /// icons, and the Android 15 contrast scrims disabled.
  static const SystemUiOverlayStyle _overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.light, // iOS: dark status bar text
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
  );

  void _updateSystemOverlayStyle() {
    SystemChrome.setSystemUIOverlayStyle(_overlayStyle);
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.0)),
        child: MaterialApp(
          navigatorKey: navigatorKey,
          navigatorObservers: [_analyticsObserver],
          title: '321 Vegan',
          debugShowCheckedModeBanner: false,
          theme: _currentTheme,
          home: CustomUpgradeAlert(
            upgrader: _upgrader,
            child: const FirstLaunchChecker(),
          ),
          // Pages with an AppBar plant their own region with only status-bar
          // fields, which drops our nav-bar styling on the next focus change;
          // this app-wide region re-asserts it every frame.
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: _overlayStyle,
            child: child!,
          ),
          locale: LanguageService.current,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: const [
            LanguageService.french,
            LanguageService.english,
          ],
        ),
      ),
    );
  }
}
