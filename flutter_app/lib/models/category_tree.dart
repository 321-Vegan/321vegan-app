import 'product_category.dart';
import 'product_of_interest.dart';

/// The Vegandex categories as a tree. On the API a category can be the
/// sub-category of another (`parent_category_id`, any depth), and a product
/// can be filed at any level: a category counts the products of its
/// sub-categories too.
///
/// Only categories with at least one product (theirs or a sub-category's)
/// are kept, so a category created before its products stays hidden. A
/// category whose parent is unknown is top-level, and a loop of parents (an
/// admin mistake) is broken rather than followed.
class CategoryTree {
  final Map<int, int> _parentOf = {};
  final Map<int, List<ProductCategory>> _children = {};
  final Map<int, List<ProductOfInterest>> _direct = {};
  final Map<int, List<ProductOfInterest>> _all = {};
  final List<ProductCategory> _roots = [];

  CategoryTree({
    required List<ProductCategory> categories,
    required List<ProductOfInterest> products,
  }) {
    final byId = {for (final c in categories) c.id: c};

    for (final c in categories) {
      final parentId = c.parentId;
      if (parentId != null &&
          byId.containsKey(parentId) &&
          !_isInLoop(c, byId)) {
        _parentOf[c.id] = parentId;
      }
    }

    for (final p in products) {
      if (byId.containsKey(p.categoryId)) {
        _direct.putIfAbsent(p.categoryId, () => []).add(p);
      }
    }

    final allChildren = <int, List<ProductCategory>>{};
    for (final c in categories) {
      final parentId = _parentOf[c.id];
      if (parentId != null) allChildren.putIfAbsent(parentId, () => []).add(c);
    }

    // Without loops every category hangs from a top-level one, so walking
    // down from those reaches them all.
    List<ProductOfInterest> collect(ProductCategory c) {
      final products = [...?_direct[c.id]];
      final kept = <ProductCategory>[];
      for (final child in allChildren[c.id] ?? const <ProductCategory>[]) {
        final childProducts = collect(child);
        if (childProducts.isNotEmpty) {
          kept.add(child);
          products.addAll(childProducts);
        }
      }
      if (kept.isNotEmpty) _children[c.id] = kept..sort(_byName);
      _all[c.id] = products..sort(_byBrandThenName);
      return products;
    }

    for (final c in categories) {
      if (!_parentOf.containsKey(c.id) && collect(c).isNotEmpty) {
        _roots.add(c);
      }
    }
    _roots.sort(_byName);
    _direct.forEach((_, list) => list.sort(_byBrandThenName));
  }

  /// Whether following [category]'s parents leads back to it.
  static bool _isInLoop(
      ProductCategory category, Map<int, ProductCategory> byId) {
    final seen = <int>{};
    var current = byId[category.parentId];
    while (current != null) {
      if (current.id == category.id) return true;
      // A loop higher up, which [category] isn't part of.
      if (!seen.add(current.id)) return false;
      current = byId[current.parentId];
    }
    return false;
  }

  /// Top-level categories, by name.
  List<ProductCategory> get roots => List.unmodifiable(_roots);

  /// [category]'s sub-categories, by name.
  List<ProductCategory> childrenOf(ProductCategory category) =>
      List.unmodifiable(_children[category.id] ?? const []);

  /// [category]'s products and those of all its sub-categories, by brand
  /// then name.
  List<ProductOfInterest> productsOf(ProductCategory category) =>
      List.unmodifiable(_all[category.id] ?? const []);

  /// Whether [categoryId] is [category] or one of its sub-categories, at any
  /// depth.
  bool contains(ProductCategory category, int categoryId) {
    int? current = categoryId;
    while (current != null) {
      if (current == category.id) return true;
      current = _parentOf[current];
    }
    return false;
  }

  /// The products filed in [category] itself, not in a sub-category, by
  /// brand then name.
  List<ProductOfInterest> directProductsOf(ProductCategory category) =>
      List.unmodifiable(_direct[category.id] ?? const []);

  static int _byName(ProductCategory a, ProductCategory b) =>
      _sortKey(a.name).compareTo(_sortKey(b.name));

  static int _byBrandThenName(ProductOfInterest a, ProductOfInterest b) {
    final brand = _sortKey(a.brandName).compareTo(_sortKey(b.brandName));
    if (brand != 0) return brand;
    return _sortKey(a.name).compareTo(_sortKey(b.name));
  }

  static const _accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'á': 'a',
    'ç': 'c',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'í': 'i',
    'ô': 'o',
    'ö': 'o',
    'ó': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ú': 'u',
    'ÿ': 'y',
    'œ': 'oe',
    'æ': 'ae',
  };

  /// Lowercase and without accents, so "Épicerie" sorts with the E's rather
  /// than after the Z's.
  static String _sortKey(String text) {
    final lower = text.toLowerCase();
    final buffer = StringBuffer();
    for (final char in lower.split('')) {
      buffer.write(_accents[char] ?? char);
    }
    return buffer.toString();
  }
}
