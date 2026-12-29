import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../models/category_tree.dart';
import '../../models/product_category.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_progress_bar.dart';
import 'vegandex_category_image.dart';
import '../shared/tap_area.dart';

/// Vegandex category cards, two per row: a sliver, for the Vegandex page's
/// scroll view (the top-level categories, under the collection illustration).
/// Sub-categories use the smaller `VegandexSubCategoryCard` instead.
class VegandexCategoryGrid extends StatelessWidget {
  final CategoryTree tree;
  final List<ProductCategory> categories;
  final Set<String> collectedEans;
  final ValueChanged<ProductCategory> onCategoryTap;

  const VegandexCategoryGrid({
    super.key,
    required this.tree,
    required this.categories,
    required this.collectedEans,
    required this.onCategoryTap,
  });

  Widget _tile(ProductCategory category) {
    final products = tree.productsOf(category);
    return VegandexCategoryTile(
      category: category,
      collected: products.where((p) => collectedEans.contains(p.ean)).length,
      total: products.length,
      subCategoryCount: tree.childrenOf(category).length,
      onTap: () => onCategoryTap(category),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SliverList.separated(
      itemCount: (categories.length + 1) ~/ 2,
      separatorBuilder: (_, __) => SizedBox(height: AppSpacing.item),
      // IntrinsicHeight gives both tiles of a row the height of the taller
      // one (a name on two lines, a sub-category count), whatever the font
      // size.
      itemBuilder: (_, row) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _tile(categories[row * 2])),
            SizedBox(width: 36.w),
            Expanded(
              child: row * 2 + 1 < categories.length
                  ? _tile(categories[row * 2 + 1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// A Vegandex category in the grid: picture, name, number of sub-categories
/// and how much of it is collected.
class VegandexCategoryTile extends StatelessWidget {
  final ProductCategory category;
  final int collected;
  final int total;
  final int subCategoryCount;
  final VoidCallback onTap;

  const VegandexCategoryTile({
    super.key,
    required this.category,
    required this.collected,
    required this.total,
    required this.subCategoryCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final complete = total > 0 && collected >= total;
    final shape = squircleBorder(
      radius: 60.r,
      side: const BorderSide(color: kBorderDefault),
    );

    return Material(
      color: Colors.white,
      shape: shape,
      child: TapArea.ink(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: EdgeInsets.all(30.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VegandexCategoryImage(category: category),
                    if (complete)
                      Positioned(
                        top: 12.w,
                        right: 12.w,
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: const BoxDecoration(
                            color: kSemanticSuccess,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check,
                              size: 54.sp, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 27.h),
              Text(
                category.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.baloo17,
              ),
              if (subCategoryCount > 0) ...[
                SizedBox(height: 6.h),
                Text(
                  subCategoryCount > 1
                      ? context.l10n.dexSubCategories(subCategoryCount)
                      : context.l10n.dexSubCategories(1),
                  style: AppTextStyles.bodyRegular12
                      .copyWith(color: Colors.grey[600]),
                ),
              ],
              // Keeps the progress at the bottom when the other tile of the
              // row is taller.
              const Spacer(),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: AppProgressBar(
                      value: total > 0 ? collected / total : 0,
                      color: complete ? kSemanticSuccess : kAccentYellow,
                      trackColor: kLockedFill,
                    ),
                  ),
                  SizedBox(width: 18.w),
                  Text(
                    '$collected/$total',
                    semanticsLabel: context.l10n.dexFoundSpoken(collected, total),
                    style: AppTextStyles.bodyBold13.copyWith(
                        color: complete ? kSemanticSuccess : kTextPrimary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
