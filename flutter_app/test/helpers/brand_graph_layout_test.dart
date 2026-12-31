import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/brand_graph_layout.dart';
import 'package:vegan_app/models/brand_tree.dart';

const _width = 350.0;
const _root = BrandNode(id: 1000, name: 'Groupe');

/// [count] brands, the first ones with the most products, and a sub-brand of
/// the last one.
({List<BrandNode> members, Map<int, int> products}) _group(int count) => (
      members: [
        _root,
        for (var i = 1; i <= count; i++)
          BrandNode(id: i, name: 'Marque $i', parentId: _root.id),
        BrandNode(id: 500, name: 'Sous-marque', parentId: count),
      ],
      products: {for (var i = 1; i <= count; i++) i: (count - i) * 5},
    );

BrandGraphLayout _layout(int count, {bool unfolded = false, int scanned = 1}) {
  final group = _group(count);
  return BrandGraphLayout(
    members: group.members,
    products: group.products,
    scanned: group.members.firstWhere((b) => b.id == scanned),
    unfolded: unfolded,
    width: _width,
  );
}

int _overlaps(BrandGraphLayout layout) {
  var overlaps = 0;
  final bubbles = layout.bubbles;
  for (var i = 0; i < bubbles.length; i++) {
    for (var j = i + 1; j < bubbles.length; j++) {
      final distance = sqrt(pow(bubbles[i].x - bubbles[j].x, 2) +
          pow(bubbles[i].y - bubbles[j].y, 2));
      if (distance < bubbles[i].radius + bubbles[j].radius - 2) overlaps++;
    }
  }
  return overlaps;
}

/// Nothing cut, nothing on top of each other.
void _expectClean(BrandGraphLayout layout, String reason) {
  expect(_overlaps(layout), 0, reason: reason);
  for (final bubble in layout.bubbles) {
    expect(bubble.x - bubble.radius, greaterThanOrEqualTo(0), reason: reason);
    expect(bubble.x + bubble.radius, lessThanOrEqualTo(_width), reason: reason);
    expect(bubble.y - bubble.radius, greaterThanOrEqualTo(0), reason: reason);
    expect(bubble.y + bubble.radius, lessThanOrEqualTo(layout.height),
        reason: reason);
  }
}

void main() {
  test('a small group is whole', () {
    for (var count = 1; count < BrandGraphLayout.foldedCount; count++) {
      final layout = _layout(count);
      expect(layout.bubbles, hasLength(count + 2));
      _expectClean(layout, '$count');
    }
  });

  test('a big group is folded', () {
    final layout = _layout(84);
    expect(layout.bubbles, hasLength(BrandGraphLayout.foldedCount + 2));
    expect(layout.bubbles.last.hidden, 85 - BrandGraphLayout.foldedCount);
    _expectClean(layout, 'folded');
  });

  test('the scanned brand is shown even folded, with the one above it', () {
    final shown = _layout(84, scanned: 500).bubbles.map((b) => b.brand?.id);
    expect(shown, containsAll([84, 500]));
    expect(shown, hasLength(BrandGraphLayout.foldedCount + 2));
  });

  test('unfolded, every brand is there', () {
    final layout = _layout(84, unfolded: true);
    expect(layout.bubbles, hasLength(86));
    expect(layout.bubbles.every((b) => b.hidden == 0), isTrue);
    _expectClean(layout, 'unfolded');
  });

  test('without overlaps whatever the number of brands', () {
    for (final count in [20, 40, 60, 120, 200]) {
      _expectClean(_layout(count, unfolded: true), '$count');
    }
  });

  test('a group always looks the same', () {
    List<double> places() => [
          for (final b in _layout(30).bubbles) ...[b.x, b.y]
        ];
    expect(places(), places());
  });
}
