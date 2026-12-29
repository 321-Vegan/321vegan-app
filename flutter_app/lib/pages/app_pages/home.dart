import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/announcements.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/widgets/shared/app_bottom_nav.dart';
import 'package:vegan_app/helpers/vegan_savings.dart';
import 'package:vegan_app/pages/app_pages/Scan/scan.dart';
import 'package:vegan_app/pages/app_pages/dashboard/dashboard_page.dart';
import 'package:vegan_app/pages/app_pages/map.dart';
import 'package:vegan_app/pages/app_pages/Veganuary/veganuary_page.dart';
import 'package:vegan_app/services/veganuary_launch.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_teaser.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_translation_notice.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:confetti/confetti.dart';
import 'package:vegan_app/services/analytics_service.dart';
import 'package:vegan_app/services/anniversary_service.dart';
import 'package:vegan_app/services/app_notification_service.dart';
import 'package:vegan_app/services/auth_service.dart';
import 'package:vegan_app/services/b12_reminder_service.dart';
import 'package:vegan_app/services/deep_link_service.dart';
import 'package:vegan_app/services/notification_service.dart';
import 'package:vegan_app/services/profile_notification_service.dart';
import 'package:vegan_app/services/push_notification_service.dart';
import 'package:vegan_app/widgets/homepage/anniversary_dialog.dart';
import 'package:vegan_app/models/restaurants/restaurant_selection.dart';
import 'package:vegan_app/widgets/auth/auth_bottom_sheet.dart';
import 'package:vegan_app/widgets/auth/terms_sheet.dart';
import 'package:vegan_app/widgets/theme/seasonal_theme_sheet.dart';
import 'package:vegan_app/widgets/restaurants/selection_page.dart';
import 'package:vegan_app/services/restaurant_api_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_detail_page.dart';

const int _dashboardTabIndex = 0;
const int _scanTabIndex = 1;
const int _mapTabIndex = 2;
const int _veganuaryTabIndex = 3;
const int _tabCount = 4;

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  static MyHomePageState? of(BuildContext context) {
    return context.findAncestorStateOfType<MyHomePageState>();
  }

  @override
  State<MyHomePage> createState() => MyHomePageState();
}

class MyHomePageState extends State<MyHomePage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  DateTime? _targetDate;
  late TabController _tabController;
  final GlobalKey<DashboardPageState> _dashboardKey = GlobalKey();
  late ConfettiController _confettiController;

  bool _notificationForcedDashboard = false;
  bool _notificationForcedVeganuary = false;
  bool _openedFromLink = false;

  /// The seasonal theme reminder's turn came on another tab (e.g. Scan,
  /// opened at launch): it opens on the first return to Accueil.
  bool _seasonalPromptPending = false;

  /// The tab last sent to the usage statistics.
  int? _trackedTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _tabController = TabController(
      initialIndex: _dashboardTabIndex,
      length: _tabCount,
      vsync: this,
    );
    // Swiping the TabBarView changes the index without going through the
    // bar's onTap; rebuild so index-dependent widgets stay in sync.
    _tabController.addListener(_onTabIndexChanged);
    _applyOpenOnScanPagePref();

    _confettiController =
        ConfettiController(duration: const Duration(seconds: 6));

    _loadTargetDate();

    // Populates ProfileNotificationService.total, read directly by the
    // Dashboard header's notification bell badge.
    ProfileNotificationService.refreshAll();

    // Listen for B12 notification taps → navigate to the Dashboard tab
    NotificationService.navigateToProfile.addListener(_onB12NotificationTap);
    // Cold start: value may already be true before this listener was registered
    WidgetsBinding.instance.addPostFrameCallback((_) => _onB12NotificationTap());

    // Listen for vegan anniversary notification taps → show congratulation popup
    NotificationService.showAnniversary.addListener(_onAnniversaryNotificationTap);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _onAnniversaryNotificationTap());

    // Listen for a pushed page (e.g. scan/sent history empty state) asking
    // to jump to the Scan tab.
    NotificationService.navigateToScan.addListener(_onNavigateToScan);

    // Veganuary morning reminder tapped → the Veganuary tab. Cold start: it
    // may already be set.
    NotificationService.navigateToVeganuary
        .addListener(_onVeganuaryNotificationTap);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _onVeganuaryNotificationTap());

    // Link to a public selection opened → its page. Cold start (or link
    // opened during the onboarding): it may already be set.
    DeepLinkService.pending.addListener(_onDeepLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onDeepLink());

    // Server push tapped (e.g. signalement answered) → what it's about.
    // Cold start: it may already be set.
    PushNotificationService.opened.addListener(_onPushOpened);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onPushOpened());

    WidgetsBinding.instance.addPostFrameCallback((_) => _showAnnouncement());

    // A little later: the Scan tab may open instead (preference, link...)
    Future.delayed(const Duration(seconds: 1), _trackTab);
  }

  /// The tab shown, for the usage statistics, once it has settled.
  void _trackTab() {
    if (!mounted || _tabController.indexIsChanging) return;
    final index = _tabController.index;
    if (index == _trackedTab) return;
    _trackedTab = index;
    AnalyticsService.tab(switch (index) {
      _dashboardTabIndex => 'Accueil',
      _scanTabIndex => 'Scan',
      _mapTabIndex => 'Carte',
      _ when VeganuaryLaunch.awaitsTranslation => 'Parcours (non traduit)',
      _ => VeganuaryLaunch.isOpen.value ? 'Parcours' : 'Parcours (teaser)',
    });
  }

  /// Once the home screen has settled, one sheet per launch: the terms to
  /// accept if they changed, or else the next unseen app news, or else the
  /// seasonal theme reminder.
  Future<void> _showAnnouncement() async {
    await Future.delayed(const Duration(seconds: 1));
    if (!mounted || !_launchSheetAllowed()) return;
    if (await TermsGate.showAtLaunch(context) || !mounted) return;
    // The terms wait for the profile (seconds): checked again
    if (!_launchSheetAllowed()) return;
    if (await AnnouncementCenter.showNext(context, home: this) || !mounted) {
      return;
    }
    await _showSeasonalPrompt();
  }

  /// The seasonal theme reminder, on the Accueil tab only (not over the
  /// scanner): from another tab, it waits for the first return to Accueil.
  Future<void> _showSeasonalPrompt() async {
    if (!mounted) return;
    if (_tabController.index != _dashboardTabIndex) {
      _seasonalPromptPending = true;
      return;
    }
    _seasonalPromptPending = false;
    await SeasonalThemePrompt.showAtLaunch(
      context,
      canShow: () =>
          _launchSheetAllowed() &&
          _tabController.index == _dashboardTabIndex &&
          !Navigator.of(context).canPop(),
    );
  }

  /// Whether a launch sheet may open: not stacked on the anniversary popup,
  /// a selection opened by a link or the Veganuary day the reminder brought
  /// the user to (also during the launch waits).
  bool _launchSheetAllowed() =>
      mounted &&
      !_notificationForcedDashboard &&
      !_notificationForcedVeganuary &&
      !_openedFromLink;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // B12 intakes from a reminder's button meanwhile, recorded first:
      // they can drop today's biweekly reminder
      B12ReminderService.applyNotificationIntakes()
          .then((_) => B12ReminderService.checkAndRescheduleIfNeeded());
      // Selections sent, signalement answers... while the app was in the
      // background (it can stay there for days)
      ProfileNotificationService.refreshAll();
    }
  }

  void _onB12NotificationTap() {
    if (NotificationService.navigateToProfile.value && mounted) {
      NotificationService.navigateToProfile.value = false;
      _notificationForcedDashboard = true;
      setState(() {
        _tabController.index = _dashboardTabIndex;
      });
    }
  }

  void _onAnniversaryNotificationTap() {
    if (NotificationService.showAnniversary.value && mounted) {
      NotificationService.showAnniversary.value = false;
      _notificationForcedDashboard = true;
      setState(() {
        _tabController.index = _dashboardTabIndex;
      });
      _confettiController.play();
      _presentAnniversaryDialog();
    }
  }

  Future<void> _presentAnniversaryDialog() async {
    // Cold start (notification tapped from a terminated app) can reach here
    // before _loadTargetDate() has populated targetDate, so load it first.
    if (_targetDate == null) {
      await _loadTargetDate();
    }
    if (_targetDate == null) return; // No vegan date → nothing to celebrate.

    final savings = computeSavings(_targetDate);
    final years = AnniversaryService.veganYears(_targetDate!);
    final scanCount = await PreferencesHelper.getTotalScanCount();

    // Backend contribution counters — only for logged-in users, and
    // best-effort (omitted when offline / the call fails).
    int? productsSent;
    int? issuesReported;
    if (AuthService.isLoggedIn) {
      final result = await AuthService.getCurrentUser();
      if (result.isSuccess && result.data != null) {
        productsSent = result.data!.nbProductsSent;
        issuesReported = result.data!.nbErrorReports;
      }
    }

    if (!mounted) return;
    showAnniversaryDialog(
      context,
      years: years,
      savings: savings,
      scanCount: scanCount,
      productsSent: productsSent,
      issuesReported: issuesReported,
    );
  }

  /// Opens the selection or restaurant of a link, over whatever is shown.
  /// The API needs an account, even for a public one: logged out, it opens
  /// once logged in.
  /// Server push tapped → the notification center (Dashboard bell), where
  /// the new notification shows unread.
  Future<void> _onPushOpened() async {
    if (PushNotificationService.opened.value == null || !mounted) return;
    PushNotificationService.opened.value = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _tabController.index = _dashboardTabIndex);
    await AppNotificationService.refresh();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _dashboardKey.currentState?.openNotifications();
  }

  void _onDeepLink() {
    final link = DeepLinkService.pending.value;
    if (link == null || !mounted) return;
    DeepLinkService.pending.value = null;
    _openedFromLink = true;

    void open() {
      if (!mounted) return;
      switch (link) {
        // The page loads it from its id (unavailable if it isn't public)
        case SelectionLink(:final id):
          SelectionPage.open(
            context,
            RestaurantSelection(
                id: id, title: '', ownerNickname: '', isOwner: false),
          );
        case RestaurantLink(:final id):
          _openRestaurantLink(id);
      }
    }

    if (AuthService.isLoggedIn) {
      open();
      return;
    }
    showAuthBottomSheet(context, onSuccess: () {
      _onLoginSuccess();
      open();
    });
  }

  /// Loads the restaurant of a link, then opens its page.
  Future<void> _openRestaurantLink(int id) async {
    final restaurant = await RestaurantApiService.getRestaurant(id);
    if (!mounted) return;
    if (restaurant == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.restaurantGone),
        backgroundColor: kSemanticError,
      ));
      return;
    }
    RestaurantDetailPage.open(context, restaurant);
  }

  void _onNavigateToScan() {
    if (NotificationService.navigateToScan.value && mounted) {
      NotificationService.navigateToScan.value = false;
      setState(() {
        _tabController.index = _scanTabIndex;
      });
    }
  }

  void _onVeganuaryNotificationTap() {
    if (NotificationService.navigateToVeganuary.value && mounted) {
      NotificationService.navigateToVeganuary.value = false;
      _notificationForcedVeganuary = true;
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() {
        _tabController.index = _veganuaryTabIndex;
      });
    }
  }

  void _onTabIndexChanged() {
    if (mounted) {
      setState(() {});
      _trackTab();
      if (_seasonalPromptPending &&
          !_tabController.indexIsChanging &&
          _tabController.index == _dashboardTabIndex) {
        _showSeasonalPrompt();
      }
    }
  }

  Future<void> _applyOpenOnScanPagePref() async {
    final shouldOpenOnScanPage =
        await PreferencesHelper.getOpenOnScanPagePref();
    if (!shouldOpenOnScanPage) return;
    await NotificationService.launchDetailsReady
        .timeout(const Duration(milliseconds: 800), onTimeout: () {});

    if (!_notificationForcedDashboard &&
        !_notificationForcedVeganuary &&
        !NotificationService.navigateToProfile.value &&
        !NotificationService.showAnniversary.value &&
        !NotificationService.navigateToVeganuary.value &&
        mounted) {
      setState(() {
        _tabController.index = _scanTabIndex;
      });
    }
  }

  Future<void> _loadTargetDate() async {
    final date = await PreferencesHelper.getSelectedDateFromPrefs();
    if (mounted) setState(() => _targetDate = date);
  }

  @override
  void dispose() {
    NotificationService.navigateToProfile.removeListener(_onB12NotificationTap);
    NotificationService.showAnniversary
        .removeListener(_onAnniversaryNotificationTap);
    NotificationService.navigateToScan.removeListener(_onNavigateToScan);
    NotificationService.navigateToVeganuary
        .removeListener(_onVeganuaryNotificationTap);
    DeepLinkService.pending.removeListener(_onDeepLink);
    PushNotificationService.opened.removeListener(_onPushOpened);
    WidgetsBinding.instance.removeObserver(this);
    _tabController.removeListener(_onTabIndexChanged);
    _tabController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  Future<void> _onLoginSuccess() async {
    await ProfileNotificationService.refreshAll();
  }

  /// Switches to the Map tab (e.g. from a Dashboard promo slide), on
  /// [layer] ('shops' or 'restaurants') if given.
  void goToMapTab({String? layer}) {
    if (layer != null) {
      PreferencesHelper.setLastMapLayerPref(layer);
      MapPage.requestedLayer.value = layer;
    }
    _tabController.animateTo(_mapTabIndex);
  }

  /// Switches to the Scan tab (e.g. from an announcement), looking up
  /// [barcode] if given.
  void goToScanTab({String? barcode}) {
    if (barcode != null) ScanPage.requestedBarcode.value = barcode;
    _tabController.animateTo(_scanTabIndex);
  }

  /// Switches to the Veganuary tab (its teaser before the opening).
  void goToVeganuaryTab() => _tabController.animateTo(_veganuaryTabIndex);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          TabBarView(
            controller: _tabController,
            children: [
              DashboardPage(key: _dashboardKey),
              ScanPage(onLoginSuccess: _onLoginSuccess),
              MapPage(onLoginSuccess: _onLoginSuccess),
              // A teaser until the course opens; in English, a word about
              // its content being in French
              ListenableBuilder(
                listenable: VeganuaryLaunch.changes,
                builder: (_, __) => VeganuaryLaunch.awaitsTranslation
                    ? const VeganuaryTranslationNotice()
                    : VeganuaryLaunch.isOpen.value
                        ? const VeganuaryPage()
                        : const VeganuaryTeaser(),
              ),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: ConfettiWidget(
                numberOfParticles: 20,
                maxBlastForce: 50.r,
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _tabController.index,
        items: [
          AppBottomNavItem(
            iconAsset: 'lib/assets/images/icons/home-off.webp',
            activeIconAsset: 'lib/assets/images/icons/home-on.webp',
            label: context.l10n.tabHome,
          ),
          AppBottomNavItem(
            iconAsset: 'lib/assets/images/icons/scan.webp',
            label: context.l10n.tabScan,
          ),
          AppBottomNavItem(
            iconAsset: 'lib/assets/images/icons/map-off.webp',
            activeIconAsset: 'lib/assets/images/icons/map-on.webp',
            label: context.l10n.tabMap,
          ),
          AppBottomNavItem(
            icon: FontAwesomeIcons.seedling,
            label: context.l10n.tabCourse,
          ),
        ],
        onTap: (int value) {
          setState(() {
            _tabController.index = value;
          });
        },
      ),
    );
  }
}
