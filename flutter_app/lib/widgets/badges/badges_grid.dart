import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../helpers/horizontal_scroll_sizing.dart';
import '../../models/badge.dart' as app_badge;
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../../models/user.dart';
import '../../services/veganuary_launch.dart';

/// Grid of every badge (unlocked first), with a tap-to-detail dialog.
/// Extracted from the former profile page so it can be reused as a
/// standalone Dashboard section.
class BadgesGrid extends StatelessWidget {
  final User? user;

  /// Weeks of the Parcours 321 Vegan done: its badge evolves with them.
  final int courseWeeks;

  const BadgesGrid({super.key, this.user, this.courseWeeks = 0});

  @override
  Widget build(BuildContext context) {
    final productsSent = user?.nbProductsSent ?? 0;
    final veganSince = user?.veganSince;
    final supporterLevel = user?.supporterLevel ?? 0;
    final errorReports = user?.nbErrorReports ?? 0;

    // Supporter badge always first, then unlocked before locked. The
    // course's one only once it's open (or started)
    final sortedBadges = [
      for (final badge in app_badge.Badges.all)
        if (badge.type != app_badge.BadgeType.veganuaryCourse ||
            VeganuaryLaunch.isOpen.value ||
            courseWeeks > 0)
          badge,
    ];
    sortedBadges.sort((a, b) {
      if (a.type == app_badge.BadgeType.supporter) return -1;
      if (b.type == app_badge.BadgeType.supporter) return 1;

      final aUnlocked = a.isUnlocked(
        productsSent: productsSent,
        veganSince: veganSince,
        supporterLevel: supporterLevel,
        errorSolved: errorReports,
        courseWeeks: courseWeeks,
      );
      final bUnlocked = b.isUnlocked(
        productsSent: productsSent,
        veganSince: veganSince,
        supporterLevel: supporterLevel,
        errorSolved: errorReports,
        courseWeeks: courseWeeks,
      );
      if (aUnlocked && !bUnlocked) return -1;
      if (!aUnlocked && bUnlocked) return 1;
      return 0;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          button: true,
          hint: context.l10n.badgesAll,
          child: GestureDetector(
            onTap: () => _showAllBadges(context, sortedBadges),
            child: Row(
              children: [
                Text(
                  context.l10n.badgesTitle,
                  style: AppTextStyles.baloo22,
                ),
                const Spacer(),
                Icon(Icons.arrow_forward, size: 54.sp, color: Colors.grey[600]),
              ],
            ),
          ),
        ),
        SizedBox(height: AppSpacing.afterTitle),
        // Badge size follows the available width (~3.3 visible) instead
        // of a fixed guess, same approach as the partner-shop cards.
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 24.0;
            final size = itemWidthForVisibleCount(
              constraints.maxWidth,
              visibleCount: 3.0,
              gap: gap,
            );
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < sortedBadges.length; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    _buildBadgeItem(
                      context,
                      badge: sortedBadges[i],
                      size: size,
                      productsSent: productsSent,
                      veganSince: veganSince,
                      supporterLevel: supporterLevel,
                      errorReports: errorReports,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// Bottom sheet listing every badge in a grid ("voir tout").
  void _showAllBadges(BuildContext context, List<app_badge.Badge> badges) {
    final productsSent = user?.nbProductsSent ?? 0;
    final veganSince = user?.veganSince;
    final supporterLevel = user?.supporterLevel ?? 0;
    final errorReports = user?.nbErrorReports ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: ShapeDecoration(
          color: Colors.white,
          shape: squircleBorderOnly(topLeft: 28.r, topRight: 28.r),
        ),
        padding: EdgeInsets.fromLTRB(24.w, 12.h, 24.w, 24.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 70.w,
                height: 8.h,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(3.r),
                ),
              ),
            ),
            SizedBox(height: 24.h),
            Semantics(
              container: true,
              header: true,
              child: Text(context.l10n.badgesTitle, style: AppTextStyles.baloo22),
            ),
            SizedBox(height: 24.h),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 24.0;
                  final size = (constraints.maxWidth - gap * 2) / 3 - 1;
                  return SingleChildScrollView(
                    child: Wrap(
                      spacing: gap,
                      runSpacing: 24.h,
                      children: [
                        for (final badge in badges)
                          _buildBadgeItem(
                            context,
                            badge: badge,
                            size: size,
                            productsSent: productsSent,
                            veganSince: veganSince,
                            supporterLevel: supporterLevel,
                            errorReports: errorReports,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgeItem(
    BuildContext context, {
    required app_badge.Badge badge,
    required double size,
    required int productsSent,
    required DateTime? veganSince,
    required int supporterLevel,
    required int errorReports,
  }) {
    final isUnlocked = badge.isUnlocked(
      productsSent: productsSent,
      veganSince: veganSince,
      supporterLevel: supporterLevel,
      errorSolved: errorReports,
      courseWeeks: courseWeeks,
    );
    return _BadgeItem(
      image: badge.icon(courseWeeks: courseWeeks),
      label: badge.spokenLabel(isUnlocked: isUnlocked),
      isUnlocked: isUnlocked,
      size: size,
      onTap: () => _showBadgeDetails(context, badge, isUnlocked),
    );
  }

  void _showBadgeDetails(
      BuildContext context, app_badge.Badge badge, bool isUnlocked) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          decoration: ShapeDecoration(
            color: Colors.white,
            shape: squircleBorder(
              radius: 24.r,
              side: const BorderSide(color: kBorderDefault),
            ),
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: EdgeInsets.all(36.w),
          child: _buildBadgeDetailsContent(badge, isUnlocked),
        ),
      ),
    );
  }

  Widget _buildBadgeDetailsContent(app_badge.Badge badge, bool isUnlocked) {
    final progress = badge.getProgress(
      productsSent: user?.nbProductsSent ?? 0,
      veganSince: user?.veganSince,
      supporterLevel: user?.supporterLevel ?? 0,
      errorSolved: user?.nbErrorReports ?? 0,
      courseWeeks: courseWeeks,
    );
    final progressText = badge.getProgressText(
      productsSent: user?.nbProductsSent ?? 0,
      veganSince: user?.veganSince,
      supporterLevel: user?.supporterLevel ?? 0,
      errorSolved: user?.nbErrorReports ?? 0,
      courseWeeks: courseWeeks,
    );

    return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _BadgeIcon(
              image: badge.icon(courseWeeks: courseWeeks),
              isUnlocked: isUnlocked,
              size: 450.w,
            ),
            SizedBox(height: 24.h),
            Text(
              badge.name,
              semanticsLabel: badge.spokenName,
              textAlign: TextAlign.center,
              style: AppTextStyles.baloo22,
            ),
            SizedBox(height: 12.h),
            Text(
              badge.description,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyRegular15.copyWith(color: Colors.grey[600]),
            ),
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              decoration: ShapeDecoration(
                color: isUnlocked
                    ? kSemanticSuccess.withValues(alpha: 0.1)
                    : Colors.orange.withValues(alpha: 0.1),
                shape: squircleBorder(
                  radius: 12.r,
                  side: BorderSide(
                    color: isUnlocked ? kSemanticSuccess : Colors.orange,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isUnlocked ? Icons.check_circle : Icons.lock_outline,
                    size: 44.sp,
                    color: isUnlocked ? kSemanticSuccess : Colors.orange,
                  ),
                  SizedBox(width: 8.w),
                  Flexible(
                    child: Text(
                      isUnlocked
                          ? l10n.badgeUnlocked
                          : badge.getRequirementText(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 40.sp,
                        fontWeight: FontWeight.w600,
                        color:
                            isUnlocked ? kSemanticSuccess : Colors.orange[700],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // The course's badge, once unlocked, still evolves
            if ((!isUnlocked ||
                    badge.type == app_badge.BadgeType.veganuaryCourse &&
                        progress < 1) &&
                progressText != null) ...[
              SizedBox(height: 24.h),
              Semantics(
                container: true,
                label: l10n.badgeProgressSpoken(progressText.replaceAll(' / ', l10n.badgeProgressOf), (progress * 100).round()),
                excludeSemantics: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      progressText,
                      style: TextStyle(
                        fontSize: 40.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()} %',
                      style: TextStyle(
                        fontSize: 40.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange[700],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: progress),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 20.h,
                      backgroundColor: Colors.grey[200],
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.orange[700]!),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
  }
}

class _BadgeItem extends StatelessWidget {
  final String image;

  /// Read by screen readers: they would otherwise guess the text drawn in
  /// the image.
  final String label;
  final bool isUnlocked;
  final double size;
  final VoidCallback onTap;

  const _BadgeItem({
    required this.image,
    required this.label,
    required this.isUnlocked,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _BadgeIcon(image: image, isUnlocked: isUnlocked, size: size),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge illustration: full-color when unlocked, greyscale otherwise.
class _BadgeIcon extends StatelessWidget {
  final String image;
  final bool isUnlocked;
  final double size;

  const _BadgeIcon({
    required this.image,
    required this.isUnlocked,
    required this.size,
  });

  static const _greyscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final picture = Opacity(
      opacity: isUnlocked ? 1.0 : 0.6,
      child: Image.asset(
        image,
        excludeFromSemantics: true,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Icon(
          Icons.emoji_events,
          size: size,
          color: isUnlocked ? Colors.amber[700] : Colors.grey[500],
        ),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: isUnlocked ? picture : ColorFiltered(colorFilter: _greyscale, child: picture),
    );
  }
}
