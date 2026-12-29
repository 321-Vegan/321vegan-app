import 'package:flutter/material.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/pages/app_pages/home.dart';
import 'package:vegan_app/services/subscription_service.dart';
import 'package:vegan_app/services/veganuary_launch.dart';
import 'package:vegan_app/widgets/shared/announcement_sheet.dart';

/// App news shown once each at launch (see [showNextAnnouncement]), oldest
/// first. Add new entries at the end with a fresh id; entries can be removed
/// once they're no longer relevant. [home] drives the buttons that switch
/// tab; null where they're never pressed (e.g. marking all seen).
List<Announcement> appAnnouncements({MyHomePageState? home}) => [
      Announcement(
        id: 'map_places',
        badge: l10n.newsNew,
        title: l10n.newsPlacesTitle,
        message: l10n.newsPlacesMessage,
        image: 'lib/assets/images/characters/avocado.webp',
        features: [
          l10n.newsPlacesFeature1,
          l10n.newsPlacesFeature2,
          l10n.newsPlacesFeature3,
        ],
        note: l10n.newsPlacesNote,
        primaryLabel: l10n.newsPlacesButton,
        onPrimary: home == null
            ? null
            : () async {
                await PreferencesHelper.setLastMapLayerPref('restaurants');
                home.goToMapTab();
              },
      ),
      Announcement(
        id: 'veganuary_course',
        badge: VeganuaryLaunch.isOpen.value ? l10n.newsNew : l10n.newsSoon,
        title: l10n.newsCourseTitle,
        message: VeganuaryLaunch.isOpen.value
            ? l10n.newsCourseMessage
            : l10n.newsCourseMessageSoon(VeganuaryLaunch.opensAtText),
        image: 'lib/assets/images/characters/watermelon.webp',
        features: [
          l10n.newsCourseFeature1,
          l10n.newsCourseFeature2,
          l10n.newsCourseFeature3,
        ],
        note: VeganuaryLaunch.isOpen.value
            ? null
            : l10n.newsCourseNote,
        primaryLabel: VeganuaryLaunch.isOpen.value ? l10n.newsCourseStart : l10n.newsCourseDiscover,
        onPrimary: home?.goToVeganuaryTab,
        shouldShow: () async => !VeganuaryLaunch.awaitsTranslation,
      ),
    ];

/// Announcements listed in the Dashboard notifications sheet, and their
/// unseen count for the bell badge (plugged into ProfileNotificationService).
class AnnouncementCenter {
  AnnouncementCenter._();

  static final ValueNotifier<int> unseenCount = ValueNotifier<int>(0);

  /// [appAnnouncements] meant for this user (their `shouldShow` passes),
  /// newest first.
  static Future<List<Announcement>> relevant({MyHomePageState? home}) async {
    final all = appAnnouncements(home: home);
    final checks = await Future.wait([
      for (final a in all) a.shouldShow?.call() ?? Future.value(true),
    ]);
    return [
      for (var i = all.length - 1; i >= 0; i--)
        if (checks[i]) all[i],
    ];
  }

  /// Ids among [announcements] the user hasn't seen yet.
  static Future<Set<String>> unseenIds(List<Announcement> announcements) async {
    return {
      for (final a in announcements)
        if (!await PreferencesHelper.hasSeenAnnouncement(a.id)) a.id,
    };
  }

  static Future<void> refreshUnseenCount() async {
    unseenCount.value = (await unseenIds(await relevant())).length;
  }

  /// Launch-time display: waits for the subscription status (audience
  /// checks depend on it), shows the next unseen announcement, then syncs
  /// the bell badge. Returns whether one was shown.
  static Future<bool> showNext(
    BuildContext context, {
    required MyHomePageState home,
  }) async {
    await SubscriptionService.waitForEntitlement();
    if (!context.mounted) return false;
    final shown =
        await showNextAnnouncement(context, appAnnouncements(home: home));
    await refreshUnseenCount();
    return shown;
  }
}
