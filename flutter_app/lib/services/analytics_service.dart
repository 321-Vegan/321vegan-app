import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:matomo_tracker/matomo_tracker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anonymous usage statistics (screens, time spent, a few key actions),
/// sent to our own Matomo: `MATOMO_URL` (its matomo.php) and
/// `MATOMO_SITE_ID` in `.env`. Without them nothing is sent at all.
///
/// Kept within the CNIL exemption for audience measurement, so no consent is
/// asked, only an opt-out switch in the settings ([AnalyticsToggle]):
/// - never the account: no Matomo User ID, and nothing in an event that
///   points to a person (id, email, nickname, barcode of a product sent...);
/// - only screens, uses of a feature and time spent: no conversion or
///   marketing measure (CNIL self-assessment tool, July 2025);
/// - no device model: a minimal user agent ([_userAgent]);
/// - the visitor id is ours, renewed every 13 months, dropped on opt-out;
/// - IP anonymised and raw data deleted (at most 25 months, 6 in ours):
///   set in Matomo, its reports kept.
class AnalyticsService {
  AnalyticsService._();

  static const _enabledKey = 'analytics_enabled';
  static const _visitorIdKey = 'analytics_visitor_id';
  static const _visitorIdSinceKey = 'analytics_visitor_id_since';

  /// The CNIL caps the lifetime of the visitor id at 13 months.
  static const _visitorIdMonths = 13;

  /// Matomo ends a visit after 30 minutes without an action: back in the
  /// app after that, the current screen is tracked again to open a new one.
  static const _newVisitAfter = Duration(minutes: 30);

  /// On unless the user turned statistics off (settings switch).
  static final ValueNotifier<bool> enabled = ValueNotifier(true);

  /// Null until [init] has read `.env`: what comes before waits.
  static bool? _configured;
  static bool _ready = false;
  static Future<void>? _starting;

  /// Actions asked before the tracker is up (first screens at launch).
  static final List<void Function(MatomoTracker)> _pending = [];
  static const _maxPending = 50;

  static ({String name, String path})? _currentScreen;

  /// Pages whose screens are their tabs or chips, tracked by the page
  /// itself ([subScreen]): the route observer leaves them alone.
  static const selfTrackedPages = {'MyHomePage', 'ProductSearchPage'};

  /// The sub-screen last shown by each of [selfTrackedPages].
  static final Map<String, ({String name, String path})> _subScreens = {};
  static DateTime? _hiddenAt;

  static String? _paywallSource;

  /// Reads the user's choice and starts the tracker if allowed. Never
  /// throws: statistics must not get in the way of the app.
  static Future<void> init() async {
    final url = dotenv.env['MATOMO_URL'];
    final siteId = dotenv.env['MATOMO_SITE_ID'];
    final configured =
        url != null && url.isNotEmpty && siteId != null && siteId.isNotEmpty;
    _configured = configured;
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_enabledKey) ?? true;
    if (!configured || !enabled.value) {
      _pending.clear();
      return;
    }
    await _start(url, siteId, prefs);
  }

  static Future<void> _start(
      String url, String siteId, SharedPreferences prefs) {
    return _starting ??= () async {
      try {
        await MatomoTracker.instance.initialize(
          url: url,
          siteId: siteId,
          visitorId: await _visitorId(prefs),
          userAgent: await _userAgent(),
          // Kept across launches: scans in a shop are often offline
          dispatchSettings: const DispatchSettings.persistent(),
        );
        await MatomoTracker.instance.setOptOut(optOut: false);
        _ready = true;
        for (final action in _pending) {
          action(MatomoTracker.instance);
        }
      } catch (e) {
        debugPrint('Matomo failed to start: $e');
      } finally {
        _pending.clear();
      }
    }();
  }

  /// The package's would send the exact model (« iPhone15,2 »): the CNIL
  /// only allows the system's major version, so a bare one Matomo can
  /// read: system, its major version, phone or tablet.
  static Future<String> _userAgent() async {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final tablet =
        (view.physicalSize / view.devicePixelRatio).shortestSide >= 600;
    String major(String version) => version.split('.').first;
    if (Platform.isIOS) {
      final ios = await DeviceInfoPlugin().iosInfo;
      final version = major(ios.systemVersion);
      return tablet
          ? 'Mozilla/5.0 (iPad; CPU OS ${version}_0 like Mac OS X)'
          : 'Mozilla/5.0 (iPhone; CPU iPhone OS ${version}_0 like Mac OS X)';
    }
    if (Platform.isAndroid) {
      final android = await DeviceInfoPlugin().androidInfo;
      final version = major(android.version.release);
      // Chrome's reduced user agent (« K » in place of the model): Matomo
      // needs its form to tell a phone from a tablet. A fake Chrome version.
      return 'Mozilla/5.0 (Linux; Android $version; K) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/0.0.0.0 '
          '${tablet ? '' : 'Mobile '}Safari/537.36';
    }
    return 'Mozilla/5.0';
  }

  /// Ours rather than the package's, to renew it after 13 months.
  static Future<String> _visitorId(SharedPreferences prefs) async {
    final id = prefs.getString(_visitorIdKey);
    final since = DateTime.tryParse(prefs.getString(_visitorIdSinceKey) ?? '');
    if (id != null && id.length == 16 && since != null) {
      final expires =
          DateTime(since.year, since.month + _visitorIdMonths, since.day);
      if (DateTime.now().isBefore(expires)) return id;
    }
    final random = Random.secure();
    final newId =
        List.generate(16, (_) => '0123456789abcdef'[random.nextInt(16)]).join();
    await prefs.setString(_visitorIdKey, newId);
    await prefs.setString(_visitorIdSinceKey, DateTime.now().toIso8601String());
    return newId;
  }

  /// The settings switch. Off: nothing more is sent, what was waiting is
  /// dropped and the visitor id forgotten (a new one if turned on again).
  static Future<void> setEnabled(bool value) async {
    enabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
    if (!value) {
      _pending.clear();
      await prefs.remove(_visitorIdKey);
      await prefs.remove(_visitorIdSinceKey);
      if (_ready) {
        final tracker = MatomoTracker.instance;
        await tracker.setOptOut(optOut: true);
        tracker.dropActions();
        tracker.pause();
      }
      return;
    }
    if (_configured != true) return;
    if (_ready) {
      await MatomoTracker.instance.setOptOut(optOut: false);
      MatomoTracker.instance.resume();
    } else {
      await _start(
          dotenv.env['MATOMO_URL']!, dotenv.env['MATOMO_SITE_ID']!, prefs);
    }
  }

  static void _run(void Function(MatomoTracker tracker) action) {
    if (_configured == false || !enabled.value) return;
    if (!_ready) {
      if (_pending.length < _maxPending) _pending.add(action);
      return;
    }
    try {
      action(MatomoTracker.instance);
    } catch (e) {
      debugPrint('Matomo: $e');
    }
  }

  /// A screen seen. Matomo measures the time spent on it until the next
  /// one (pings keep the last one's time right).
  static void screen(String name, {String? path}) {
    final screen = (name: name, path: path ?? '/page/$name');
    _currentScreen = screen;
    _run((tracker) =>
        tracker.trackPageViewWithName(actionName: name, path: screen.path));
  }

  /// A screen inside [page] (one of [selfTrackedPages]): a tab, a chip.
  static void subScreen(String page, String name, {required String path}) {
    _subScreens[page] = (name: name, path: path);
    screen(name, path: path);
  }

  /// A tab of the bottom bar, shown as « Onglet <name> ».
  static void tab(String name) =>
      subScreen('MyHomePage', 'Onglet $name', path: '/onglet/${_slug(name)}');

  /// A chip of the product search, shown as « Recherche <name> ».
  static void searchCategory(String name) =>
      subScreen('ProductSearchPage', 'Recherche $name',
          path: '/recherche/${_slug(name)}');

  /// Back on [page] from a page above: its sub-screen is seen again.
  static void backTo(String page) {
    final sub = _subScreens[page];
    if (sub != null) screen(sub.name, path: sub.path);
  }

  /// A key action: [category] and [action] in French, as they read in
  /// Matomo (« Scan » / « Produit scanné »). [name] details it, never with
  /// anything that points to a person.
  static void event(String category, String action,
      {String? name, num? value}) {
    _run((tracker) => tracker.trackEvent(
          eventInfo: EventInfo(
            category: category,
            action: action,
            name: name,
            value: value,
          ),
        ));
  }

  /// The subscription page opened from [source] (« Paramètres »,
  /// « Fin du parcours »...): which screens lead to it.
  static void paywallShown(String source) {
    _paywallSource = source;
    event('Abonnement', 'Offre affichée', name: source);
  }

  /// « S'abonner » pressed: the use of a button. Never the store's answer
  /// (purchase done or not): measuring conversions is marketing, outside
  /// the CNIL exemption. Subscriptions are counted by the API and stores.
  static void purchaseStarted() {
    event('Abonnement', 'Achat lancé', name: _paywallSource);
  }

  /// App in the background: sends what's waiting and stops the pings, so
  /// the time away doesn't count on the last screen.
  static void onHide() {
    _hiddenAt = DateTime.now();
    if (_ready && enabled.value) MatomoTracker.instance.pause();
  }

  static void onShow() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (!_ready || !enabled.value) return;
    MatomoTracker.instance.resume();
    final current = _currentScreen;
    if (hiddenAt != null &&
        current != null &&
        DateTime.now().difference(hiddenAt) > _newVisitAfter) {
      screen(current.name, path: current.path);
    }
  }

  static String _slug(String name) {
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'ç': 'c',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
    };
    return name
        .toLowerCase()
        .split('')
        .map((char) => accents[char] ?? char)
        .join()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
  }
}

/// Tracks the pages pushed on the navigator, named after their widget
/// (`SettingsPage`...) or their [RouteSettings.name] when given: the app's
/// routes have none. Sheets and dialogs count as time on the page below.
class AnalyticsRouteObserver extends RouteObserver<ModalRoute<dynamic>> {
  /// The title of each page in Matomo; its address keeps the widget's name
  /// (`/page/SettingsPage`). A page missing here shows its widget's name.
  static const _titles = {
    'OnboardingPage': 'Bienvenue',
    'SettingsPage': 'Paramètres',
    'SubscriptionPage': 'Abonnement',
    'AvatarSelectionPage': "Choix de l'avatar",
    'RemerciementsPage': 'Remerciements',
    'ScanHistoryPage': 'Historique des scans',
    'SentProductsPage': 'Produits envoyés',
    'ErrorReportsPage': 'Signalements',
    'MyContributionsPage': 'Mes contributions',
    'ProductReviewPage': 'Vérification des produits',
    'B12InfoPage': 'B12 : informations',
    'VegandexPage': 'Vegandex',
    'VegandexCategoryPage': 'Vegandex : catégorie',
    'PartnersPage': 'Partenaires',
    'PhotoViewerPage': 'Photo en grand',
    'RestaurantDetailPage': 'Fiche restaurant',
    'MapSearchPage': 'Carte : recherche',
    'MapFilterPage': 'Carte : filtres',
    'MapRestaurantListPage': 'Carte : liste des restaurants',
    'CreateRestaurantPage': 'Lieu : formulaire',
    'PinPickerPage': "Lieu : choix de l'emplacement",
    'StopEditorPage': 'Lieu : arrêt du food truck',
    'SavedRestaurantsPage': 'Lieux enregistrés',
    'SelectionPage': 'Sélection',
    'SelectionMapPage': 'Sélection : carte',
    'SelectionEditorPage': 'Sélection : édition',
    '_RestaurantPickerPage': "Sélection : choix d'un lieu",
    'PublicSelectionsPage': 'Sélections publiques',
    'VeganuaryDayPage': 'Parcours : jour',
    'VeganuaryRecipePage': 'Parcours : recette',
    'VeganuaryWeeksPage': 'Parcours : semaines',
    'VeganuaryWeekRecapPage': 'Parcours : récap de la semaine',
  };

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is PageRoute) _trackAfterBuild(route, pushed: true);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route is PageRoute && previousRoute is PageRoute) {
      _track(previousRoute, pushed: false);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute is PageRoute) _trackAfterBuild(newRoute, pushed: true);
  }

  /// The page's widget only exists once the route has been built.
  void _trackAfterBuild(PageRoute<dynamic> route, {required bool pushed}) {
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _track(route, pushed: pushed));
  }

  void _track(PageRoute<dynamic> route, {required bool pushed}) {
    final name = _nameOf(route);
    if (name == null) return;
    if (AnalyticsService.selfTrackedPages.contains(name)) {
      // Pushed: the page tracks its own sub-screen, once built
      if (!pushed) AnalyticsService.backTo(name);
      return;
    }
    AnalyticsService.screen(_titles[name] ?? name, path: '/page/$name');
  }

  static String? _nameOf(PageRoute<dynamic> route) {
    final name = route.settings.name;
    if (name != null && name != '/') return name;
    final context = route.subtreeContext;
    if (context == null) return null;

    // The first widget named like a page, near the top of the route
    String? found;
    void visit(Element element, int depth) {
      if (found != null || depth > 40) return;
      final type = element.widget.runtimeType.toString();
      if (type.endsWith('Page') || type.endsWith('Screen')) {
        found = type;
        return;
      }
      element.visitChildElements((child) => visit(child, depth + 1));
    }

    context.visitChildElements((child) => visit(child, 0));
    return found;
  }
}
