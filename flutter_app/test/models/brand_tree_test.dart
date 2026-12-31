import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/models/brand_tree.dart';

Map<String, dynamic> _row(int id, String name, [int? parentId]) =>
    {'id': id, 'name': name, 'parent_id': parentId};

void main() {
  final tree = BrandTree.fromRows([
    _row(75, 'Nestlé'),
    _row(438, 'Perrier', 75),
    _row(6330, 'Maison Perrier', 438),
    _row(2423, 'Traditional World Foods'),
    _row(193, 'Kikkoman', 2423),
    _row(2318, 'Thai World Import & Export Co'),
    _row(1386, 'Cock Brand', 2318),
    _row(1337, 'Cock', 1386),
    _row(162, 'Alnatura'),
    _row(1, 'Boucle A', 2),
    _row(2, 'Boucle B', 1),
  ]);

  test('the group of a brand is at the top, at any depth', () {
    final group = tree.groupOf(brandId: 6330)!;
    expect(group.root.name, 'Nestlé');
    expect(group.brand.name, 'Maison Perrier');
    expect(group.brandCount, 2);
    expect(group.isRoot, isFalse);
    expect(tree.groupOf(brandId: 75)!.isRoot, isTrue);
  });

  test('parents come before their sub-brands', () {
    final group = tree.groupOf(brandId: 75)!;
    expect(tree.membersOf(group.root).map((b) => b.name),
        ['Nestlé', 'Perrier', 'Maison Perrier']);
  });

  test('by name, for a product updated from the API', () {
    expect(tree.groupOf(name: ' perrier ')!.root.name, 'Nestlé');
    expect(tree.groupOf(name: 'Une description'), isNull);
    expect(tree.groupOf(), isNull);
  });

  test('a brand to avoid because of its group stays so after an API update',
      () {
    expect(tree.fullName(name: 'Maison Perrier'),
        'Maison Perrier, Perrier, Nestlé');
    expect(BoycottData.findBrand('Maison Perrier'), isNull);
    expect(BoycottData.findBrand(tree.fullName(name: 'Maison Perrier')!),
        isNotNull);
    expect(tree.fullName(name: 'Kikkoman'), 'Kikkoman');
    expect(tree.fullName(name: 'Une description'), isNull);
    expect(tree.fullName(brandId: 6330), 'Maison Perrier, Perrier, Nestlé');
  });

  test('a brand on its own has no group', () {
    expect(tree.groupOf(brandId: 162), isNull);
  });

  test('a distributor is not a group', () {
    expect(tree.groupOf(brandId: 193), isNull);
    expect(tree.groupOf(brandId: 2423), isNull);
    // The brands under it keep their own group
    expect(tree.groupOf(brandId: 1337)!.root.name, 'Cock Brand');
  });

  test('a loop in the data ends', () {
    expect(tree.groupOf(brandId: 1)!.brandCount, 1);
  });

  test('no brands: the sample database', () {
    expect(BrandTree.empty.groupOf(brandId: 75, name: 'Nestlé'), isNull);
  });
}
