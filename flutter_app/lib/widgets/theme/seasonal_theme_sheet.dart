import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../helpers/theme_helper.dart';
import '../../models/seasonal_theme.dart';
import '../../services/analytics_service.dart';
import '../../services/subscription_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_background.dart';
import '../shared/app_button.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/premium_badge.dart';
import 'theme_selector_modal.dart';

/// Once per season, at launch: [SeasonalThemeSheet] reminds that the
/// season's theme exists. Not shown, and the season counts as done, if
/// that theme is already the active one. Its button opens the theme
/// selector on that season's card (to switch, or to subscribe).
class SeasonalThemePrompt {
  SeasonalThemePrompt._();

  /// The [ThemeHelper.seasonPeriodKey] the season was last done for.
  static const _shownKey = 'seasonal_theme_prompt_shown';

  /// Shows the sheet if it's due and [canShow] (checked last, after the
  /// awaits) still allows it. Not due yet, it waits for a later launch.
  /// Returns whether it was shown, to show nothing else in its place.
  static Future<bool> showAtLaunch(
    BuildContext context, {
    required bool Function() canShow,
  }) async {
    // Only on a confirmed subscription status: on an expired cached one,
    // maybe renewed since, a subscriber would get the non-subscriber sheet
    if (!SubscriptionService.isEntitlementConfirmed) return false;

    final now = DateTime.now();
    final period = ThemeHelper.seasonPeriodKey(now);
    final season = ThemeHelper.getCurrentSeason(now);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_shownKey) == period) return false;

    // Its theme on already: nothing to remind this season, even if it's
    // turned off later
    final active = await ThemeHelper.getCurrentTheme();
    if (active.season == season) {
      await prefs.setString(_shownKey, period);
      return false;
    }

    if (!context.mounted || !canShow()) return false;
    unawaited(prefs.setString(_shownKey, period));
    final theme = ThemeHelper.getThemeBySeason(season);
    AnalyticsService.event('Thèmes', 'Rappel de saison affiché',
        name: theme.name);

    final open = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SeasonalThemeSheet(theme: theme),
    );
    if (open == true && context.mounted) {
      AnalyticsService.event('Thèmes', 'Rappel de saison ouvert',
          name: theme.name);
      await ThemeSelectorModal.show(
        context,
        initialSeason: season,
        source: 'Thèmes (rappel de saison)',
      );
    }
    return true;
  }

  /// Fresh install: no reminder for the season the app was installed in.
  static Future<void> markCurrentSeasonShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shownKey, ThemeHelper.seasonPeriodKey());
  }
}

/// "L'hiver est là !": the season's theme in a sheet dressed with it (its
/// gradient, particles and drawings). Pops true to see the theme, false
/// for later.
class SeasonalThemeSheet extends StatelessWidget {
  final SeasonalTheme theme;

  const SeasonalThemeSheet({super.key, required this.theme});

  String get _title => switch (theme.season) {
        Season.spring => 'Le printemps est là !',
        Season.summer => "L'été est là !",
        Season.autumn => "L'automne est là !",
        _ => "L'hiver est là !",
      };

  String get _particles => switch (theme.season) {
        Season.spring => 'des fleurs qui virevoltent',
        Season.summer => 'des fruits qui flottent',
        Season.autumn => 'des feuilles qui tombent',
        _ => 'de la neige qui tombe',
      };

  String _drawing(String name) =>
      'lib/assets/themes/cards/$name-${theme.season.name}.webp';

  @override
  Widget build(BuildContext context) {
    // Drawings and texts exist for the four seasons only
    assert(theme.isPremium, 'A season, not the default theme');
    final isSubscribed = SubscriptionService.isSubscribed;

    final isWinter = theme.season == Season.winter;
    final sheet = BottomSheetShell(
      radius: _radius,
      // No white under the gradient: it would tint its anti-aliased edge
      backgroundColor: Colors.transparent,
      // Under the ice, it would only show through its gaps
      showHandle: !isWinter,
      // The app background, as the theme paints it, with fewer particles
      // for a smaller area
      background: Theme(
        data: Theme.of(context).copyWith(extensions: [
          theme.copyWith(particleCount: (theme.particleCount * 0.5).round()),
        ]),
        child: const AppBackground(child: SizedBox.expand()),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildScene(),
              SizedBox(height: 36.h),
              Text(
                _title,
                style: AppTextStyles.baloo26,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16.h),
              Text(
                "Passez l'app aux couleurs de la saison avec le thème "
                '${theme.name} : $_particles et des dessins de saison sur '
                "l'accueil.",
                style: AppTextStyles.bodyRegular15.copyWith(
                  color: Colors.grey[700],
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              if (!isSubscribed) ...[
                SizedBox(height: 24.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PremiumBadge(size: 48.sp),
                    SizedBox(width: 12.w),
                    Flexible(
                      child: Text(
                        "Inclus dans l'abonnement, qui fait vivre 321 Vegan",
                        style: AppTextStyles.bodyMedium13
                            .copyWith(color: Colors.grey[700]),
                      ),
                    ),
                  ],
                ),
              ],
              SizedBox(height: 40.h),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Plus tard',
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.grey[700]!,
                      borderColor: kBorderDefault,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: isSubscribed
                          ? 'Passer au thème ${theme.name}'
                          : 'Voir le thème ${theme.name}',
                      backgroundColor: theme.primaryColor,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!isWinter) return sheet;

    // Winter: ice laid over the sheet's top edge, in front of it, as on the
    // home cards: its snow sticks out above the edge, which the modal route
    // doesn't clip.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        sheet,
        Positioned(
          top: 0,
          // As wide as the flat part of the top edge, moved right: its left
          // tip rests on that flat part, its sloping right end follows the
          // right corner's curve. Any closer to the side, it would stick out
          // past the corner on a phone; on a tablet, where the ice is
          // bigger, it ends just inside.
          left: 2 * _radius - _iceRightGap,
          right: _iceRightGap,
          child: IgnorePointer(
            // Raised by a share of its own height, the same at any sheet
            // width (640 at most on a tablet): its left tip, 27 px down the
            // 156 of the image, rests on the edge, and the snow beyond it
            // sticks out above
            child: FractionalTranslation(
              translation: const Offset(0, -27 / 156),
              child: Image.asset(
                'lib/assets/themes/ice_2.webp',
                fit: BoxFit.fitWidth,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The sheet's top corners.
  static const double _radius = 24;

  /// Between the winter ice's right end and the sheet's side.
  static const double _iceRightGap = 3;

  /// The season's hen, surrounded by the other drawings of the season,
  /// popping in one after the other. In `.r`, one scale on both axes: with
  /// `.w` sizes in an `.h` box, a tablet's drawings would overflow it.
  Widget _buildScene() {
    return SizedBox(
      height: 560.r,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 10.r,
            top: 0,
            child: _Drawing(
              asset: _drawing('leaf'),
              size: 230.r,
              angle: -0.25,
              delay: 250,
            ),
          ),
          Positioned(
            left: 90.r,
            bottom: 10.r,
            child: _Drawing(
              asset: _drawing('water'),
              size: 180.r,
              angle: 0.12,
              delay: 400,
            ),
          ),
          Positioned(
            right: 10.r,
            top: 80.r,
            child: _Drawing(
              asset: _drawing('planet'),
              size: 230.r,
              angle: 0.15,
              delay: 550,
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _Drawing(
              asset: _drawing('poule'),
              size: 480.r,
              delay: 0,
            ),
          ),
        ],
      ),
    );
  }
}

/// A drawing that pops in (grows with a bounce, fades in) after [delay] ms.
class _Drawing extends StatelessWidget {
  final String asset;
  final double size;
  final double angle;
  final int delay;

  const _Drawing({
    required this.asset,
    required this.size,
    this.angle = 0,
    required this.delay,
  });

  @override
  Widget build(BuildContext context) {
    const pop = 600;
    final total = delay + pop;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (context, t, child) {
        // Waits [delay], then plays the pop on the rest of the timeline
        final p = ((t * total - delay) / pop).clamp(0.0, 1.0);
        return Opacity(
          opacity: Curves.easeOut.transform(p),
          child: Transform.scale(
            scale: 0.6 + 0.4 * Curves.elasticOut.transform(p),
            child: Transform.rotate(angle: angle, child: child),
          ),
        );
      },
      child: Image.asset(asset, width: size, height: size),
    );
  }
}
