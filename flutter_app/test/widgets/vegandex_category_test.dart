import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/category_tree.dart';
import 'package:vegan_app/models/product_category.dart';
import 'package:vegan_app/models/product_of_interest.dart';
import 'package:vegan_app/pages/app_pages/Vegandex/vegandex_category_page.dart';
import 'package:vegan_app/widgets/vegandex/category_grid.dart';
import 'package:vegan_app/widgets/vegandex/vegandex_product_card.dart';
import 'package:vegan_app/widgets/vegandex/vegandex_sub_category_card.dart';

ProductOfInterest _product(String ean, int categoryId, String name) =>
    ProductOfInterest(
      ean: ean,
      name: name,
      image: '',
      type: 'popular',
      categoryId: categoryId,
      brandId: 1,
      id: int.parse(ean),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      categoryName: '',
      brandName: 'Marque',
    );

final _dairy = ProductCategory(id: 1, name: 'Produits laitiers');
final _tree = CategoryTree(
  categories: [
    _dairy,
    ProductCategory(id: 2, name: 'Yaourts', parentId: 1),
    ProductCategory(id: 3, name: 'Fromages', parentId: 1),
  ],
  products: [
    _product('1', 2, 'Yaourt soja'),
    _product('2', 2, 'Yaourt coco'),
    _product('3', 3, 'Camembert'),
    _product('4', 1, 'Crème'),
  ],
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(1170, 2532),
    builder: (_, __) => MaterialApp(home: child),
  ));
}

void main() {
  testWidgets('a category without image shows its initial', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: SizedBox(
          width: 500,
          child: VegandexCategoryTile(
            category: ProductCategory(id: 1, name: 'épicerie'),
            collected: 1,
            total: 3,
            subCategoryCount: 2,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('É'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('2 sous-catégories'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
  });

  testWidgets(
      'a category page shows its sub-categories as cards, then its '
      'own products', (tester) async {
    await _pump(
      tester,
      VegandexCategoryPage(
        tree: _tree,
        category: _dairy,
        collectedEans: const {'1', '3'},
      ),
    );

    // Title with the whole category's count
    expect(find.text('Produits laitiers'), findsOneWidget);
    expect(find.text('2/4'), findsOneWidget);
    // A card per sub-category, with its own count
    expect(find.byType(VegandexSubCategoryCard), findsNWidgets(2));
    expect(find.text('Fromages'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text('Yaourts'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    // Then the products filed in the category itself, without a title
    expect(find.text('Autres produits'), findsNothing);
    expect(find.byType(VegandexProductCard), findsOneWidget);
    expect(find.text('Crème'), findsOneWidget);
  });

  testWidgets('a sub-category card opens its page', (tester) async {
    await _pump(
      tester,
      VegandexCategoryPage(
        tree: _tree,
        category: _dairy,
        collectedEans: const {'1'},
      ),
    );

    await tester.tap(find.text('Yaourts'));
    await tester.pumpAndSettle();

    expect(find.text('Produits laitiers'), findsNothing);
    expect(find.text('Yaourts'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.byType(VegandexSubCategoryCard), findsNothing);
    expect(find.text('Autres produits'), findsNothing);
    expect(find.text('Yaourt soja'), findsOneWidget);
    expect(find.text('Yaourt coco'), findsOneWidget);
  });
}
