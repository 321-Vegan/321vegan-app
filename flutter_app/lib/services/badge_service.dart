import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../models/badge.dart' as app_badge;
import '../models/user.dart';
import '../widgets/badges/badge_unlock_modal.dart';
import 'veganuary_service.dart';

class BadgeService {
  static const String _unlockedBadgesKey = 'unlocked_badges';

  static List<String> getUnlockedBadgeIds({
    required int productsSent,
    required DateTime? veganSince,
    required int supporterLevel,
    required int errorReports,
    int courseWeeks = 0,
  }) {
    final unlockedBadges = <String>[];

    for (final badge in app_badge.Badges.all) {
      if (badge.isUnlocked(
        productsSent: productsSent,
        veganSince: veganSince,
        supporterLevel: supporterLevel,
        errorSolved: errorReports,
        courseWeeks: courseWeeks,
      )) {
        unlockedBadges.add(badge.id);
      }
    }

    return unlockedBadges;
  }

  static Future<List<String>> getPreviouslyUnlockedBadges() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_unlockedBadgesKey) ?? [];
    } catch (e) {
      debugPrint('Error loading previously unlocked badges: $e');
      return [];
    }
  }

  static Future<void> saveUnlockedBadges(List<String> badgeIds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_unlockedBadgesKey, badgeIds);
    } catch (e) {
      debugPrint('Error saving unlocked badges: $e');
    }
  }

  static Future<List<app_badge.Badge>> detectNewlyUnlockedBadges(
      User user) async {
    final currentlyUnlocked = getUnlockedBadgeIds(
      productsSent: user.nbProductsSent ?? 0,
      veganSince: user.veganSince,
      supporterLevel: user.supporterLevel ?? 0,
      errorReports: user.nbErrorReports ?? 0,
      courseWeeks: await VeganuaryService.weeksDone(),
    );

    final previouslyUnlocked = await getPreviouslyUnlockedBadges();

    final newBadgeIds = currentlyUnlocked
        .where((id) => !previouslyUnlocked.contains(id))
        .toList();

    if (newBadgeIds.isNotEmpty) {
      await saveUnlockedBadges(currentlyUnlocked);
    }

    return toShow(newBadgeIds);
  }

  /// Among the badges just unlocked ([newIds]), those to show in their
  /// sheet. Not the course's: it has its own, at the end of its week
  /// ([showCourseBadge]); here it would show up on the next check, a
  /// product sent.
  @visibleForTesting
  static List<app_badge.Badge> toShow(Iterable<String> newIds) => [
        for (final badge in app_badge.Badges.all)
          if (newIds.contains(badge.id) &&
              badge.type != app_badge.BadgeType.veganuaryCourse)
            badge,
      ];

  static Future<void> checkAndShowNewBadges(
    BuildContext context,
    User user, {
    bool mounted = true,
  }) async {
    if (!mounted) return;

    final newBadges = await detectNewlyUnlockedBadges(user);

    if (newBadges.isNotEmpty && context.mounted) {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => BadgeUnlockModal(badges: newBadges),
      );
    }
  }

  /// The Parcours 321 Vegan's badge, unlocked at the end of its first week
  /// or evolved at the end of the next ones ([weeksDone]): its sheet, from
  /// the page of the day done. Logged in or not, like the badges grid.
  static Future<void> showCourseBadge(
    BuildContext context, {
    required int weeksDone,
  }) {
    final badge = app_badge.Badges.all.singleWhere(
        (badge) => badge.type == app_badge.BadgeType.veganuaryCourse);
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => BadgeUnlockModal(
        badges: [badge],
        courseWeeks: weeksDone,
        title: weeksDone > 1 ? context.l10n.badgeEvolves : null,
      ),
    );
  }

  /// Call on first login or profile creation to seed the badge baseline.
  static Future<void> initializeBadgeTracking(User user) async {
    final currentlyUnlocked = getUnlockedBadgeIds(
      productsSent: user.nbProductsSent ?? 0,
      veganSince: user.veganSince,
      supporterLevel: user.supporterLevel ?? 0,
      errorReports: user.nbErrorReports ?? 0,
      courseWeeks: await VeganuaryService.weeksDone(),
    );

    final previouslyUnlocked = await getPreviouslyUnlockedBadges();
    if (previouslyUnlocked.isEmpty) {
      await saveUnlockedBadges(currentlyUnlocked);
    }
  }

  /// Force update the unlocked badges (useful for debugging or reset)
  static Future<void> forceUpdateUnlockedBadges(User user) async {
    final currentlyUnlocked = getUnlockedBadgeIds(
      productsSent: user.nbProductsSent ?? 0,
      veganSince: user.veganSince,
      supporterLevel: user.supporterLevel ?? 0,
      errorReports: user.nbErrorReports ?? 0,
      courseWeeks: await VeganuaryService.weeksDone(),
    );

    await saveUnlockedBadges(currentlyUnlocked);
  }

  /// Clear all badge tracking (for logout or account deletion)
  static Future<void> clearBadgeTracking() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unlockedBadgesKey);
    } catch (e) {
      debugPrint('Error clearing badge tracking: $e');
    }
  }
}
