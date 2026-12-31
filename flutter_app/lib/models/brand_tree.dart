/// A brand of the local products database.
class BrandNode {
  final int id;
  final String name;

  /// Null for the head of a group, and under a distributor
  /// ([BrandTree.distributorIds]).
  final int? parentId;

  const BrandNode({required this.id, required this.name, this.parentId});
}

/// The group a scanned product's brand belongs to.
class BrandGroup {
  final BrandNode root;
  final BrandNode brand;

  /// The brands of the group, without [root].
  final int brandCount;

  const BrandGroup({
    required this.root,
    required this.brand,
    required this.brandCount,
  });

  bool get isRoot => root.id == brand.id;
}

/// All the brands of a group ([BrandTree.membersOf]), and their number of
/// products by brand id.
typedef BrandGroupData = ({List<BrandNode> members, Map<int, int> products});

/// Who owns which brand.
class BrandTree {
  /// Parents that only import or distribute their brands, set as parents to
  /// have someone to write to: showing them as a group would say that
  /// Kikkoman belongs to its French importer. Their links are ignored.
  static const Set<int> distributorIds = {
    1269, // Starwell
    1287, // Herman Kuijper
    1359, // Agidra
    2092, // Tang Frères
    2260, // Interpol
    2318, // Thai World Import & Export Co
    2366, // T&T Foods
    2374, // Terr'Asia
    2397, // East West Distribution
    2423, // Traditional World Foods
    3878, // Mosaïque distribution
    5026, // IBB
    5223, // Paris Store
    6083, // San Shin International
    6377, // Heuschen & Schrouff
    7091, // Hanjo International
    7761, // Asian food service
    7804, // Asia Express Food
    7805, // TodayFood
    7851, // Oriental Merchants
    7889, // SRG International
    8094, // SDP Rungis
    8100, // LX France
    8184, // Ô Asia
    8186, // SDV France
    8223, // LTP Import Export
    8850, // Méditerranée Distribution
    8875, // Asia Food Co
    8921, // AZ Distrib
    8925, // My Candy Shop
    9485, // RMS International
  };

  static const BrandTree empty = BrandTree._({}, {}, {});

  final Map<int, BrandNode> _byId;
  final Map<String, BrandNode> _byName;
  final Map<int, List<BrandNode>> _children;

  const BrandTree._(this._byId, this._byName, this._children);

  /// From the rows (`id`, `name`, `parent_id`) of the `brands` table.
  factory BrandTree.fromRows(List<Map<String, dynamic>> rows) {
    final byId = <int, BrandNode>{};
    final byName = <String, BrandNode>{};
    final children = <int, List<BrandNode>>{};
    for (final row in rows) {
      final parentId = row['parent_id'] as int?;
      final node = BrandNode(
        id: row['id'] as int,
        name: (row['name'] as String).trim(),
        parentId: distributorIds.contains(parentId) ? null : parentId,
      );
      byId[node.id] = node;
      byName[node.name.toLowerCase()] = node;
      if (node.parentId case final parent?) {
        (children[parent] ??= []).add(node);
      }
    }
    return BrandTree._(byId, byName, children);
  }

  /// The brand then its parents, closest first. Stops at a brand already
  /// seen: a loop in the data must not freeze the app.
  List<BrandNode> lineage(BrandNode brand) {
    final seen = <int>{};
    final lineage = <BrandNode>[];
    BrandNode? node = brand;
    while (node != null && seen.add(node.id)) {
      lineage.add(node);
      node = _byId[node.parentId];
    }
    return lineage;
  }

  /// "Alesto, Lidl": the brand then its parents, null if it isn't known. See
  /// [groupOf] for [name].
  String? fullName({int? brandId, String? name}) {
    final brand = _find(brandId, name);
    return brand == null
        ? null
        : lineage(brand).map((parent) => parent.name).join(', ');
  }

  BrandNode? _find(int? brandId, String? name) =>
      _byId[brandId] ?? _byName[name?.trim().toLowerCase()];

  /// [root] then all the brands under it, parents before their sub-brands.
  List<BrandNode> membersOf(BrandNode root) {
    final seen = {root.id};
    final members = [root];
    for (var i = 0; i < members.length; i++) {
      for (final child in _children[members[i].id] ?? const <BrandNode>[]) {
        if (seen.add(child.id)) members.add(child);
      }
    }
    return members;
  }

  /// The group of a product's brand, null for a brand on its own. By [name]
  /// when the id is unknown: a product updated from the API only keeps the
  /// name of its brand.
  BrandGroup? groupOf({int? brandId, String? name}) {
    final brand = _find(brandId, name);
    if (brand == null) return null;
    final root = lineage(brand).last;
    final count = membersOf(root).length - 1;
    if (count == 0) return null;
    return BrandGroup(root: root, brand: brand, brandCount: count);
  }
}
