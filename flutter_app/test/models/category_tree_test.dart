import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/category_tree.dart';
import 'package:vegan_app/models/product_category.dart';
import 'package:vegan_app/models/product_of_interest.dart';

ProductCategory _category(int id, String name, {int? parent}) =>
    ProductCategory(id: id, name: name, parentId: parent);

ProductOfInterest _product(String ean, int categoryId,
        {String name = 'Produit', String brand = 'Marque'}) =>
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
      brandName: brand,
    );

List<String> _names(List<ProductCategory> categories) =>
    categories.map((c) => c.name).toList();

void main() {
  group('ProductCategory.fromJson', () {
    test('reads the parent and tolerates a category without image', () {
      final category = ProductCategory.fromJson({
        'id': 3,
        'name': 'Yaourts',
        'image': null,
        'parent_category_id': 1,
      });
      expect(category.image, '');
      expect(category.parentId, 1);
    });

    test('a category from an API without parents is top-level', () {
      final category = ProductCategory.fromJson(
          {'id': 1, 'name': 'Desserts', 'image': 'uploads/desserts.png'});
      expect(category.image, 'uploads/desserts.png');
      expect(category.parentId, isNull);
    });
  });

  group('CategoryTree', () {
    final dairy = _category(1, 'Produits laitiers');
    final yogurts = _category(2, 'Yaourts', parent: 1);
    final cheeses = _category(3, 'Fromages', parent: 1);
    final grocery = _category(4, 'Épicerie');
    final desserts = _category(5, 'Desserts');

    final tree = CategoryTree(
      categories: [dairy, yogurts, cheeses, grocery, desserts],
      products: [
        _product('1', 2, brand: 'Sojasun'),
        _product('2', 2, brand: 'Alpro'),
        _product('3', 3),
        _product('4', 1, name: 'Crème'),
        _product('5', 4),
        _product('6', 5),
        // Unknown category: left out
        _product('7', 99),
      ],
    );

    test('top-level categories are sorted by name, accents ignored', () {
      expect(_names(tree.roots), ['Desserts', 'Épicerie', 'Produits laitiers']);
    });

    test('a category counts the products of its sub-categories', () {
      expect(tree.productsOf(dairy).map((p) => p.ean), ['2', '4', '3', '1']);
      expect(tree.productsOf(yogurts).map((p) => p.ean), ['2', '1']);
    });

    test('sub-categories are listed under their parent, by name', () {
      expect(_names(tree.childrenOf(dairy)), ['Fromages', 'Yaourts']);
      expect(tree.childrenOf(yogurts), isEmpty);
    });

    test('direct products leave out those of the sub-categories', () {
      expect(tree.directProductsOf(dairy).map((p) => p.ean), ['4']);
      expect(tree.directProductsOf(yogurts).map((p) => p.ean), ['2', '1']);
    });

    test('contains a category and its sub-categories, not its parent', () {
      expect(tree.contains(dairy, 1), isTrue);
      expect(tree.contains(dairy, 2), isTrue);
      expect(tree.contains(yogurts, 1), isFalse);
      expect(tree.contains(grocery, 2), isFalse);
    });

    test('categories without any product are hidden', () {
      final tree = CategoryTree(
        categories: [
          dairy,
          yogurts,
          cheeses,
          _category(6, 'Boissons'),
          _category(7, 'Laits', parent: 6),
        ],
        products: [_product('1', 2)],
      );
      expect(_names(tree.roots), ['Produits laitiers']);
      expect(_names(tree.childrenOf(dairy)), ['Yaourts']);
      expect(tree.productsOf(dairy), hasLength(1));
    });

    test('sub-categories of sub-categories count in every ancestor', () {
      final tree = CategoryTree(
        categories: [
          dairy,
          yogurts,
          _category(8, 'Yaourts à boire', parent: 2),
        ],
        products: [_product('1', 8)],
      );
      expect(tree.productsOf(dairy), hasLength(1));
      expect(tree.productsOf(yogurts), hasLength(1));
      expect(tree.contains(dairy, 8), isTrue);
    });

    test('a category whose parent is unknown is top-level', () {
      final tree = CategoryTree(
        categories: [_category(2, 'Yaourts', parent: 42)],
        products: [_product('1', 2)],
      );
      expect(_names(tree.roots), ['Yaourts']);
    });

    test('a loop of parents is broken instead of followed', () {
      final tree = CategoryTree(
        categories: [
          _category(1, 'A', parent: 2),
          _category(2, 'B', parent: 1),
          _category(3, 'C', parent: 1),
          _category(4, 'D', parent: 4),
        ],
        products: [
          _product('1', 1),
          _product('2', 2),
          _product('3', 3),
          _product('4', 4),
        ],
      );
      expect(_names(tree.roots), ['A', 'B', 'D']);
      expect(_names(tree.childrenOf(tree.roots.first)), ['C']);
      expect(tree.productsOf(tree.roots.first), hasLength(2));
    });
  });
}
