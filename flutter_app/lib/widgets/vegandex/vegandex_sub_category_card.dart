import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../models/product_category.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_progress_bar.dart';
import 'vegandex_category_image.dart';
import '../shared/tap_area.dart';

/// A sub-category on its parent's Vegandex page: the size of a
/// [VegandexProductCard], in the same three-per-row grid (before the
/// products), so a lone sub-category leaves no gap next to it.
class VegandexSubCategoryCard extends StatelessWidget {
  final ProductCategory category;
  final int collected;
  final int total;
  final VoidCallback onTap;

  const VegandexSubCategoryCard({
    super.key,
    required this.category,
    required this.collected,
    required this.total,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final complete = total > 0 && collected >= total;
    final shape = squircleBorder(
        radius: 24.r, side: const BorderSide(color: kBorderDefault));

    return Material(
      color: Colors.white,
      shape: shape,
      child: TapArea.ink(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VegandexCategoryImage(category: category),
                    if (complete)
                      Positioned(
                        top: 6.w,
                        right: 6.w,
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: const BoxDecoration(
                            color: kSemanticSuccess,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check,
                              size: 64.sp, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Takes what the bar leaves, so a long name is cut
                    // rather than overflowing the grid's fixed row height.
                    Expanded(
                      child: Text(
                        category.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.baloo17,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: AppProgressBar(
                            value: total > 0 ? collected / total : 0,
                            color: complete ? kSemanticSuccess : kAccentYellow,
                            trackColor: kLockedFill,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          '$collected/$total',
                          semanticsLabel: context.l10n.dexFoundSpoken(collected, total),
                          style: AppTextStyles.bodyBold11.copyWith(
                              color:
                                  complete ? kSemanticSuccess : kTextPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
