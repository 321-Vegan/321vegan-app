import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/reviews/star_rating.dart';

/// A product's average rating, "★ 4,3  12 avis", or "Pas encore de note".
///
/// Display only: the card around it opens the details, where the user rates.
/// The caller provides the rating (fetched once at scan time and cached on the
/// scan history entry, like the Nutri-Score).
class ProductRatingPill extends StatelessWidget {
  /// Approved ratings average and count; null while unknown.
  final double? average;
  final int? count;

  /// When the rating is unknown: hide it (scan result, still loading
  /// or offline) or show "Noter ce produit" (scan history entry
  /// scanned before ratings were cached).
  final bool hideWhenUnknown;

  const ProductRatingPill({
    super.key,
    this.average,
    this.count,
    this.hideWhenUnknown = true,
  });

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    final average = this.average;

    if (count == null || average == null) {
      if (hideWhenUnknown) return const SizedBox.shrink();
      return _invite(context, context.l10n.resultRate);
    }
    if (count == 0) return _invite(context, context.l10n.resultNoRating);

    final value = formatRatingAverage(average);
    final reviews = formatRatingCount(count);
    return _line(
      context,
      icon: Icons.star_rounded,
      label: '${context.l10n.ratingSpoken(value)}, $reviews',
      children: [
        Text(value, style: AppTextStyles.bodyBold15),
        SizedBox(width: 12.w),
        Flexible(child: _greyText(reviews)),
      ],
    );
  }

  /// Nothing to show yet: an empty star.
  Widget _invite(BuildContext context, String text) => _line(
        context,
        icon: Icons.star_outline_rounded,
        label: text,
        children: [Flexible(child: _greyText(text))],
      );

  Widget _greyText(String text) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.bodyMedium15.copyWith(color: Colors.grey[600]),
      );

  /// A plain line and not a colored tag: next to the verdict, the rating is
  /// only extra information.
  Widget _line(
    BuildContext context, {
    required IconData icon,
    required String label,
    required List<Widget> children,
  }) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 6.h),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // As wide as the icon of the verdict above
            SizedBox(
              width: 64.w,
              child: Icon(icon, size: 60.sp, color: kAccentYellow),
            ),
            SizedBox(width: 16.w),
            ...children,
          ],
        ),
      ),
    );
  }
}
