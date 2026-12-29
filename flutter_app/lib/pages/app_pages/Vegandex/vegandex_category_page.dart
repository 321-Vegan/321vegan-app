import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../../models/category_tree.dart';
import '../../../models/product_category.dart';
import '../../../models/product_of_interest.dart';
import '../../../services/analytics_service.dart';
import '../../../themes/app_colors.dart';
import '../../../themes/app_spacing.dart';
import '../../../themes/app_text_styles.dart';
import '../../../widgets/reviews/product_ratings_sheet.dart';
import '../../../widgets/shared/app_background.dart';
import '../../../widgets/shared/empty_state_view.dart';
import '../../../widgets/vegandex/vegandex_count_pill.dart';
import '../../../widgets/vegandex/vegandex_product_card.dart';
import '../../../widgets/vegandex/vegandex_sub_category_card.dart';

/// A Vegandex category, three cards per row: its sub-categories first (each
/// opens its own page, at any depth), then the products filed in the
/// category itself, in the same grid and without a title (they are the
/// category's own products, e.g. "Viande" next to its "Charcuterie"
/// sub-category).
class VegandexCategoryPage extends StatelessWidget {
  final CategoryTree tree;
  final ProductCategory category;
  final Set<String> collectedEans;

  const VegandexCategoryPage({
    super.key,
    required this.tree,
    required this.category,
    required this.collectedEans,
  });

  static Future<void> open(
    BuildContext context, {
    required CategoryTree tree,
    required ProductCategory category,
    required Set<String> collectedEans,
  }) {
    // Which categories are looked at (the page itself is a screen)
    AnalyticsService.event('Vegandex', 'Catégorie ouverte',
        name: category.name);
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VegandexCategoryPage(
          tree: tree,
          category: category,
          collectedEans: collectedEans,
        ),
      ),
    );
  }

  int _collectedIn(List<ProductOfInterest> products) =>
      products.where((p) => collectedEans.contains(p.ean)).length;

  @override
  Widget build(BuildContext context) {
    final products = tree.productsOf(category);
    final subCategories = tree.childrenOf(category);
    final ownProducts = tree.directProductsOf(category);
    final horizontal = AppSpacing.pageHorizontal;

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  category.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.baloo22,
                ),
              ),
              SizedBox(width: 18.w),
              VegandexCountPill(
                collected: _collectedIn(products),
                total: products.length,
              ),
            ],
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: kTextPrimary,
        ),
        body: SafeArea(
          top: false,
          child: CustomScrollView(
            slivers: [
              if (products.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    title: context.l10n.dexNoProduct,
                    subtitle:
                        context.l10n.dexNoProductDetail,
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: horizontal),
                sliver: _buildGrid(context, subCategories, ownProducts),
              ),
              SliverToBoxAdapter(child: SizedBox(height: AppSpacing.section)),
            ],
          ),
        ),
      ),
    );
  }

  /// Sub-categories then the category's own products, in one grid so they
  /// share rows (a lone sub-category has two products next to it).
  Widget _buildGrid(
    BuildContext context,
    List<ProductCategory> subCategories,
    List<ProductOfInterest> products,
  ) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const crossAxisCount = 3;
        final spacing = 16.w;
        final cellWidth =
            (constraints.crossAxisExtent - spacing * (crossAxisCount - 1)) /
                crossAxisCount;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 16.h,
            mainAxisExtent: VegandexProductCard.heightFor(cellWidth),
          ),
          itemCount: subCategories.length + products.length,
          itemBuilder: (_, index) {
            if (index < subCategories.length) {
              final subCategory = subCategories[index];
              final subProducts = tree.productsOf(subCategory);
              return VegandexSubCategoryCard(
                category: subCategory,
                collected: _collectedIn(subProducts),
                total: subProducts.length,
                onTap: () => open(
                  context,
                  tree: tree,
                  category: subCategory,
                  collectedEans: collectedEans,
                ),
              );
            }
            final product = products[index - subCategories.length];
            return VegandexProductCard(
              product: product,
              collected: collectedEans.contains(product.ean),
              onTap: () => showProductRatingsSheet(
                context,
                ean: product.ean,
                productName: product.name,
                brandName: product.brandName,
              ),
            );
          },
        );
      },
    );
  }
}
