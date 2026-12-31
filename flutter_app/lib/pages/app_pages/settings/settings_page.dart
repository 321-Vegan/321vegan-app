import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import '../../../helpers/legal_links.dart';
import '../../../helpers/preference_helper.dart';
import '../../../models/seasonal_theme.dart';
import '../../../models/user.dart';
import '../../../models/vegandex_progress.dart';
import '../../../services/auth_service.dart';
import '../../../services/b12_reminder_service.dart';
import '../../../services/badge_service.dart';
import '../../../services/language_service.dart';
import '../../../services/products_of_interest_cache.dart';
import '../../../services/push_notification_service.dart';
import '../../../services/veganuary_launch.dart';
import '../../../widgets/auth/change_email_modal.dart';
import '../../../widgets/auth/change_password_modal.dart';
import '../../../widgets/auth/profile_sheet.dart';
import '../../../widgets/settings/analytics_toggle.dart';
import '../../../widgets/settings/language_button.dart';
import '../../../widgets/settings/settings_row_tile.dart';
import '../../../widgets/settings/settings_section.dart';
import '../../../themes/app_colors.dart';
import '../../../themes/app_shapes.dart';
import '../../../themes/app_spacing.dart';
import '../../../widgets/settings/settings_toggle_tile.dart';
import '../../../widgets/shared/app_background.dart';
import '../../../widgets/shared/app_button.dart';
import '../../../widgets/shared/icon_snack_bar.dart';
import '../../../widgets/shared/premium_badge.dart';
import '../../../widgets/shared/push_permission_prompt.dart';
import '../../../widgets/shared/shine_wrapper.dart';
import '../../../widgets/shared/social_feedback_buttons.dart';
import '../../../widgets/shared/vegan_since_date_modal.dart';
import '../../../widgets/theme/theme_selector_modal.dart';
import '../../../widgets/veganuary/veganuary_reminder_toggle.dart';
import '../../../main.dart';
import '../home.dart';
import '../Profile/auth_gate_page.dart';
import '../Profile/avatar_selection_page.dart';
import '../Profile/b12_history_sheet.dart';
import '../Profile/b12_info_page.dart';
import '../Profile/remerciements_page.dart';
import '../../../widgets/b12/b12_reminder_settings_modal.dart';
import '../Scan/scan_history_page.dart';
import '../Scan/sent_products_page.dart';
import '../Vegandex/vegandex_page.dart';
import 'package:vegan_app/services/subscription_service.dart';
import '../Profile/error_reports_page.dart';
import '../Profile/my_contributions_page.dart';
import '../Profile/saved_restaurants_page.dart';
import '../Profile/subscription_page.dart';
import '../../../widgets/shared/tap_area.dart';

/// Full-screen "Paramètres", reached from the Dashboard's gear icon.
/// Logged-out users see the existing login/register flow ([AuthGatePage])
/// unchanged; logged-in users see the redesigned settings list.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  User? _user;
  String? _avatar;
  bool _isLoading = true;

  /// "25/37" on the Vegandex row, null until loaded (or without products).
  VegandexProgress? _vegandexProgress;

  bool _b12RemindersEnabled = false;
  DateTime? _b12NextReminder;
  bool _showBoycott = true;
  bool _showScores = true;
  bool _hapticFeedback = true;
  bool _openOnScanPage = false;

  bool _pushEnabled = false;

  /// The emails choice shown while it's being saved, then the user's.
  bool? _marketingEmailsSaving;

  /// Back from the phone settings (snack bar "Réglages"): the notifications
  /// switch follows the OS permission given or removed there.
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _refreshPushEnabled);
    _loadAll();
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  Future<void> _refreshPushEnabled() async {
    final pushEnabled = await PushNotificationService.isEnabled();
    if (mounted) setState(() => _pushEnabled = pushEnabled);
  }

  /// After logging in from the Settings auth gate, land on the Dashboard
  /// (the "accueil") rather than staying on this Paramètres screen.
  void _goToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MyHomePage()),
      (route) => false,
    );
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadUser(),
      _loadPreferences(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadUser() async {
    final avatar = await PreferencesHelper.getAvatar();
    User? user;
    if (AuthService.isLoggedIn) {
      final isFirstFetchThisSession = AuthService.currentUser == null;
      var result = await AuthService.getCurrentUser();
      // Cold start: the first /auth/me can fail transiently (network stack
      // not up yet, or a token-refresh race). Retry once before falling
      // back so the page doesn't render as logged-out.
      if (!result.isSuccess && result.error == 'NETWORK_ERROR') {
        await Future.delayed(const Duration(seconds: 2));
        result = await AuthService.getCurrentUser();
      }
      if (result.isSuccess) {
        user = result.data;
        if (user != null && isFirstFetchThisSession) {
          await BadgeService.initializeBadgeTracking(user);
        }
      } else {
        // Transient failure — keep the last known-good profile.
        user = AuthService.currentUser;
      }
    }
    if (!mounted) return;
    setState(() {
      _avatar = avatar;
      _user = user;
    });
    if (user != null) _loadVegandexProgress(user);
  }

  /// From the cached products, like the Vegandex page, so both show the
  /// same count.
  Future<void> _loadVegandexProgress(User user) async {
    final products = await ProductsOfInterestCache.loadProductsOfInterest();
    if (!mounted || products.isEmpty) return;
    setState(() => _vegandexProgress =
        VegandexProgress.of(products, VegandexProgress.collectedEans(user)));
  }

  /// "Prochaine prise : aujourd'hui/demain/<jour> à HH:mm" — null while
  /// reminders are off or nothing is scheduled yet. A dose, not a
  /// reminder: except biweekly ones, today's reminder still shows once
  /// taken (OS-repeating triggers can't skip a day).
  String? get _b12NextReminderLabel {
    final next = _b12NextReminder;
    if (!_b12RemindersEnabled || next == null) return null;

    final dayLabel = B12ReminderService.relativeDayLabel(next);
    final timeLabel = DateFormat('HH:mm').format(next);
    return context.l10n.settingsB12Next(dayLabel, timeLabel);
  }

  Future<void> _loadPreferences() async {
    final b12Settings = await B12ReminderService.getSettings();
    final b12Next = await B12ReminderService.getNextNotificationTime();
    final showBoycott = await PreferencesHelper.getShowBoycottPref();
    final showScores = await PreferencesHelper.getShowScoresPref();
    final hapticFeedback = await PreferencesHelper.getHapticFeedbackPref();
    final openOnScanPage = await PreferencesHelper.getOpenOnScanPagePref();
    final pushEnabled = await PushNotificationService.isEnabled();
    if (!mounted) return;
    setState(() {
      _b12RemindersEnabled = b12Settings.enabled;
      _b12NextReminder = b12Next;
      _showBoycott = showBoycott;
      _showScores = showScores;
      _hapticFeedback = hapticFeedback;
      _openOnScanPage = openOnScanPage;
      _pushEnabled = pushEnabled;
    });
  }

  Future<void> _toggleMarketingEmails(bool value) async {
    setState(() => _marketingEmailsSaving = value);
    final saved = await AuthService.setMarketingEmails(value);
    if (!mounted) return;
    setState(() {
      _marketingEmailsSaving = null;
      if (saved) _user = AuthService.currentUser;
    });
    if (!saved) {
      showResultSnackBar(
          context, context.l10n.settingsEmailsFailed,
          error: true);
    }
  }

  Future<void> _togglePushNotifications(bool value) async {
    setState(() => _pushEnabled = value);
    final enabled = await PushNotificationService.setEnabled(value);
    if (!mounted) return;
    setState(() => _pushEnabled = enabled);
    if (value && !enabled) showPushBlockedSnackBar(context);
  }

  // Turning it on needs a frequency/time first, so it opens the B12 settings
  // page rather than scheduling with a possibly stale/missing frequency.
  Future<void> _toggleB12Reminders(bool value) async {
    if (value) {
      await _openB12Settings();
      return;
    }
    final settings = await B12ReminderService.getSettings();
    await B12ReminderService.scheduleReminder(
        settings.copyWith(enabled: value));
    if (mounted) {
      setState(() {
        _b12RemindersEnabled = value;
        _b12NextReminder = null;
      });
    }
  }

  Future<void> _pickVeganDate() async {
    final sheetResult = await showModalBottomSheet<VeganDateResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VeganSinceDateModal(initialDate: _user?.veganSince),
    );
    if (sheetResult == null) return;

    if (sheetResult.action == VeganDateAction.delete) {
      setState(() => _isLoading = true);
      await PreferencesHelper.removeSelectedDateFromPrefs();
      final result = await AuthService.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (result.isSuccess) _user = result.data;
      });
      return;
    }

    final picked = sheetResult.date!;
    if (picked == _user?.veganSince) return;

    setState(() => _isLoading = true);
    await PreferencesHelper.addSelectedDateToPrefs(picked);
    final result = await AuthService.getCurrentUser();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (result.isSuccess) _user = result.data;
    });
    if (result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.settingsVeganSinceSaved),
          backgroundColor: kSemanticSuccess,
        ),
      );
    }
  }

  void _openAvatarSelection() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AvatarSelectionPage(
          currentAvatar: _avatar,
          onAvatarUpdated: _loadUser,
        ),
      ),
    );
  }

  void _showThemeSelector() => ThemeSelectorModal.show(context);

  Future<void> _openProfileSheet() async {
    final user = _user;
    if (user == null) return;
    final updated = await showProfileSheet(context, user);
    if (updated != null && mounted) setState(() => _user = updated);
  }

  void _openChangeEmailModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ChangeEmailModal(
        currentEmail: _user?.email ?? '',
      ),
    );
  }

  void _openChangePasswordModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ChangePasswordModal(),
    );
  }

  Future<void> _openB12Settings() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const B12ReminderSettingsModal(),
    );
    // Frequency/enabled may have changed there — resync the "Rappels" switch.
    if (mounted) _loadPreferences();
  }

  void _openB12History() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const B12HistorySheet(),
    );
  }

  void _openB12Info() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const B12InfoPage()),
    );
  }

  void _openErrorReports() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ErrorReportsPage()),
    );
  }

  Future<void> _openMyContributions() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MyContributionsPage()),
    );
    // Ratings may have been added or edited from the list.
    if (mounted) _loadUser();
  }

  Future<void> _handleLogout() async {
    setState(() => _isLoading = true);
    final result = await AuthService.logout();
    await BadgeService.clearBadgeTracking();
    if (result.isSuccess) {
      // Clear subscription state so a premium seasonal theme doesn't keep
      // showing for the now signed-out (or different) user.
      await SubscriptionService.reset();
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result.isSuccess) {
      if (mounted) await MyApp.of(context)?.updateTheme();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.settingsLogoutDone),
          backgroundColor: kSemanticSuccess,
        ),
      );
      setState(() => _user = null);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? context.l10n.settingsLogoutFailed),
          backgroundColor: kSemanticError,
        ),
      );
    }
  }

  Future<void> _handleDeleteAccount() async {
    setState(() => _isLoading = true);
    final result = await AuthService.deleteAccount(context, _user);
    await BadgeService.clearBadgeTracking();
    if (result.isSuccess) {
      await SubscriptionService.reset();
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (result.isSuccess) {
      if (mounted) await MyApp.of(context)?.updateTheme();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.settingsDeleteDone),
          backgroundColor: kSemanticSuccess,
        ),
      );
      setState(() => _user = null);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(result.error ?? context.l10n.settingsDeleteFailed),
          backgroundColor: kSemanticError,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            context.l10n.settingsTitle,
            style: AppTextStyles.baloo22,
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Colors.black87,
          actions: [
            Padding(
              padding: EdgeInsets.only(right: 24.w),
              child: const LanguageButton(),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : AuthService.isLoggedIn
                  ? _buildLoggedInBody(context)
                  : SingleChildScrollView(
                      child: Column(
                        children: [
                          AuthGatePage(onLoginSuccess: _goToHome),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                                AppSpacing.pageHorizontal,
                                0,
                                AppSpacing.pageHorizontal,
                                32.h),
                            child: _buildLegalSection(),
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildLoggedInBody(BuildContext context) {
    final themeName =
        Theme.of(context).extension<SeasonalTheme>()?.label(context.l10n) ??
            context.l10n.settingsThemeNone;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          AppSpacing.pageHorizontal, 8.h, AppSpacing.pageHorizontal, 32.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Stack(
              children: [
                TapArea(
                  label: context.l10n.settingsAvatar,
                  onTap: _openAvatarSelection,
                  // Raw image, no disc background: the avatar assets are
                  // irregular shapes with transparency.
                  child: SizedBox(
                    width: 320.w,
                    height: 320.w,
                    child: Image.asset(
                      'lib/assets/avatars/${_avatar ?? 'cochon.png'}',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Icon(
                        Icons.person,
                        size: 64.sp,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    onTap: _openAvatarSelection,
                    // Figma "Button/Primary/Small": hug 34, radius 12,
                    // padding 8 — ×3 for ScreenUtil units.
                    child: Container(
                      padding: EdgeInsets.all(24.w),
                      decoration: ShapeDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: squircleBorder(radius: 36.r),
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(Icons.edit, size: 54.sp, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.section),
          _buildPremiumBanner(context),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsAccount,
            children: [
              SettingsRowTile(
                label: context.l10n.settingsNickname,
                value: _user?.nickname ?? '',
                secondaryValue: _user?.friendCode != null
                    ? context.l10n.settingsFriendCode(_user!.friendCode!)
                    : null,
                onTap: _openProfileSheet,
              ),
              SettingsRowTile(
                label: context.l10n.settingsVeganSince,
                value: _user?.veganSince != null
                    ? DateFormat.yMMMd(LanguageService.formatLocale)
                        .format(_user!.veganSince!)
                    : context.l10n.settingsVeganNever,
                onTap: _pickVeganDate,
              ),
              SettingsRowTile(
                label: context.l10n.settingsTheme,
                labelSuffix: const PremiumBadge(),
                value: themeName,
                onTap: _showThemeSelector,
              ),
              SettingsRowTile(
                label: context.l10n.settingsEmail,
                value: _user?.email ?? '',
                onTap: _openChangeEmailModal,
              ),
              SettingsRowTile(
                label: context.l10n.settingsPassword,
                value: '••••••',
                onTap: _openChangePasswordModal,
              ),
              // Server pushes (answers to signalements...)
              SettingsToggleTile(
                title: context.l10n.settingsNotifications,
                value: _pushEnabled,
                onChanged: _togglePushNotifications,
              ),
              SettingsToggleTile(
                title: context.l10n.settingsEmails,
                value: _marketingEmailsSaving ??
                    _user?.marketingEmails ??
                    false,
                onChanged: _toggleMarketingEmails,
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsB12,
            children: [
              SettingsToggleTile(
                title: context.l10n.settingsB12Reminders,
                subtitle: _b12NextReminderLabel,
                value: _b12RemindersEnabled,
                onChanged: _toggleB12Reminders,
                onTap: _openB12Settings,
              ),
              SettingsRowTile(
                label: context.l10n.settingsB12History,
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 32.sp, color: Colors.grey[400]),
                onTap: _openB12History,
              ),
              SettingsRowTile(
                label: context.l10n.settingsB12Info,
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 32.sp, color: Colors.grey[400]),
                onTap: _openB12Info,
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsProducts,
            children: [
              SettingsRowTile(
                label: context.l10n.settingsScanned,
                value: '${_user?.scanCount ?? 0}',
                onTap: () async {
                  final history = await PreferencesHelper.getScanHistory();
                  if (!context.mounted) return;
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ScanHistoryPage(scanHistory: history),
                    ),
                  );
                  // The scores can be turned off from a product's details
                  _loadPreferences();
                },
              ),
              SettingsRowTile(
                label: context.l10n.settingsSent,
                value: '${_user?.nbProductsSent ?? 0}',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SentProductsPage()),
                ),
              ),
              SettingsRowTile(
                label: context.l10n.settingsReports,
                value: '${_user?.nbErrorReports ?? 0}',
                onTap: _openErrorReports,
              ),
              SettingsRowTile(
                label: 'Vegandex',
                value: _vegandexProgress?.label,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VegandexPage()),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsPlaces,
            children: [
              SettingsRowTile(
                label: context.l10n.settingsSavedPlaces,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const SavedRestaurantsPage()),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsContributions,
            children: [
              SettingsRowTile(
                label: context.l10n.settingsMyContributions,
                onTap: _openMyContributions,
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SettingsSection(
            title: context.l10n.settingsScan,
            children: [
              SettingsToggleTile(
                title: context.l10n.settingsBoycott,
                value: _showBoycott,
                onChanged: (value) async {
                  await PreferencesHelper.setShowBoycottPref(value);
                  if (mounted) setState(() => _showBoycott = value);
                },
              ),
              SettingsToggleTile(
                title: context.l10n.settingsScores,
                value: _showScores,
                onChanged: (value) async {
                  await PreferencesHelper.setShowScoresPref(value);
                  if (mounted) setState(() => _showScores = value);
                },
              ),
              SettingsToggleTile(
                title: context.l10n.settingsVibrate,
                value: _hapticFeedback,
                onChanged: (value) async {
                  await PreferencesHelper.setHapticFeedbackPref(value);
                  if (mounted) setState(() => _hapticFeedback = value);
                },
              ),
              SettingsToggleTile(
                title: context.l10n.settingsOpenOnScan,
                value: _openOnScanPage,
                onChanged: (value) async {
                  await PreferencesHelper.setOpenOnScanPagePref(value);
                  if (mounted) setState(() => _openOnScanPage = value);
                },
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          // Once the course is open (its tab shows a teaser before)
          ListenableBuilder(
            listenable: VeganuaryLaunch.changes,
            builder: (context, _) => !VeganuaryLaunch.isOpen.value ||
                    VeganuaryLaunch.awaitsTranslation
                ? const SizedBox.shrink()
                : Padding(
                    padding: EdgeInsets.only(bottom: AppSpacing.section),
                    child: SettingsSection(
                      title: context.l10n.courseName,
                      children: const [VeganuaryReminderToggle()],
                    ),
                  ),
          ),
          SettingsSection(
            title: context.l10n.settingsCommunity,
            children: [
              SettingsRowTile(
                label: context.l10n.settingsInstagram,
                labelSuffix: Image.asset(
                  'lib/assets/logo_instagram.png',
                  width: 48.sp,
                  height: 48.sp,
                ),
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 32.sp, color: Colors.grey[400]),
                onTap: () => SocialFeedbackButtons.openInstagram(context),
              ),
              SettingsRowTile(
                label: context.l10n.settingsRate,
                labelSuffix:
                    Icon(Icons.star, size: 48.sp, color: kAccentYellow),
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 32.sp, color: Colors.grey[400]),
                onTap: () => SocialFeedbackButtons.rateApp(context),
              ),
              SettingsRowTile(
                label: context.l10n.settingsThanks,
                labelSuffix:
                    Icon(Icons.favorite, size: 48.sp, color: kAccentYellow),
                trailing: Icon(Icons.arrow_forward_ios,
                    size: 32.sp, color: Colors.grey[400]),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RemerciementsPage()),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          _buildLegalSection(),
          SizedBox(height: AppSpacing.section),
          AppButton(
            label: context.l10n.settingsLogout,
            backgroundColor: Theme.of(context).colorScheme.primary,
            onPressed: _handleLogout,
          ),
          SizedBox(height: AppSpacing.section),
          AppButton(
            label: context.l10n.settingsDelete,
            backgroundColor: kAccentYellow,
            onPressed: _handleDeleteAccount,
          ),
        ],
      ),
    );
  }

  /// The usage statistics switch and the legal pages, logged in or not.
  Widget _buildLegalSection() {
    return SettingsSection(
      title: context.l10n.settingsLegal,
      children: [
        const AnalyticsToggle(),
        for (final (label, url) in [
          (context.l10n.settingsTerms, kTermsUrl),
          (context.l10n.settingsPrivacy, kPrivacyPolicyUrl),
          (context.l10n.settingsLegalNotice, kLegalNoticeUrl),
        ])
          SettingsRowTile(
            label: label,
            trailing: Icon(Icons.arrow_forward_ios,
                size: 32.sp, color: Colors.grey[400]),
            onTap: () => openLegalPage(url),
          ),
      ],
    );
  }

  /// Green banner matching the Figma "Passez Premium !" card, with a yellow
  /// call-to-action while not subscribed and the pineapple illustration.
  Widget _buildPremiumBanner(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isSubscribed = SubscriptionService.isSubscribed;

    return TapArea(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => const SubscriptionPage(source: 'Paramètres')),
      ).then((_) {
        if (mounted) setState(() {});
      }),
      child: ShineWrapper(
        borderRadius: 24,
        child: Container(
          decoration: ShapeDecoration(
            gradient: LinearGradient(
              colors: [primary, primary.withAlpha(190)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: squircleBorder(radius: 60.r),
          ),
          padding: EdgeInsets.symmetric(horizontal: 45.w, vertical: 60.h),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            isSubscribed
                                ? context.l10n.settingsPremiumActive
                                : context.l10n.settingsPremium,
                            style: AppTextStyles.baloo26
                                .copyWith(color: Colors.white),
                          ),
                        ),
                        SizedBox(width: 14.w),
                        Image.asset(
                          'lib/assets/images/icons/crown-line.webp',
                          width: 54.sp,
                          height: 54.sp,
                          color: kAccentYellow,
                          colorBlendMode: BlendMode.srcIn,
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      isSubscribed
                          ? context.l10n.settingsPremiumActiveDetail
                          : context.l10n.settingsPremiumDetail,
                      style: TextStyle(
                        fontSize: 42.sp,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    if (!isSubscribed) ...[
                      SizedBox(height: 16.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 45.w, vertical: 10.h),
                        decoration: ShapeDecoration(
                          color: kAccentYellow,
                          shape: squircleBorder(radius: 30),
                        ),
                        child: Text(
                          context.l10n.settingsPremiumButton,
                          style: TextStyle(
                            fontSize: 42.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(width: 20.w),
              SizedBox(
                width: 270.w,
                height: 270.w,
                child: Image.asset(
                  'lib/assets/images/buy-premium/pineapple.webp',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
