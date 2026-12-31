import 'dart:math';

import 'package:vegan_app/models/brand_tree.dart';

/// A circle of the graph of a group: a brand, or the bubble that unfolds the
/// [hidden] ones. [x] and [y] are its center.
class BrandBubble {
  final BrandNode? brand;
  final int hidden;
  final BrandBubble? parent;
  final double radius;
  double x;
  double y;

  BrandBubble._({
    this.brand,
    this.hidden = 0,
    this.parent,
    required this.radius,
    this.x = 0,
    this.y = 0,
  });
}

/// Places the brands of a group around it, in a given width: each is pulled
/// towards its parent and pushed away by the others. No randomness, so a
/// group always looks the same.
class BrandGraphLayout {
  /// Brands shown around a big group before it is unfolded.
  static const int foldedCount = 9;

  static const double _rootRadius = 46;
  static const double _othersRadius = 30;

  /// Between a brand and its parent, for the arm to be seen.
  static const double _gap = 26;
  static const double _margin = 2;

  /// The group first, and parents before their sub-brands.
  final List<BrandBubble> bubbles;

  final double width;

  /// As tall as needed.
  final double height;

  const BrandGraphLayout._(this.bubbles, this.width, this.height);

  /// [members]: see [BrandTree.membersOf]. [products]: number of products by
  /// brand id, for the size of the bubbles and to choose the ones shown first.
  factory BrandGraphLayout({
    required List<BrandNode> members,
    required Map<int, int> products,
    required BrandNode scanned,
    required bool unfolded,
    required double width,
  }) {
    int count(BrandNode brand) => products[brand.id] ?? 0;
    int byProducts(BrandNode a, BrandNode b) {
      final byCount = count(b).compareTo(count(a));
      return byCount != 0 ? byCount : a.name.compareTo(b.name);
    }

    final root = members.first;
    final brands = members.skip(1).toList();
    // Not folded for a single brand: its bubble takes the same place
    final shown = unfolded || brands.length <= foldedCount + 1
        ? {for (final brand in brands) brand.id}
        : _mainBrands(root, brands, byProducts, scanned);

    final depth = {root.id: 0};
    for (final brand in brands) {
      depth[brand.id] = (depth[brand.parentId] ?? 0) + 1;
    }
    // Parents first, then the biggest
    final ordered = brands.where((b) => shown.contains(b.id)).toList()
      ..sort((a, b) {
        final byDepth = depth[a.id]!.compareTo(depth[b.id]!);
        return byDepth != 0 ? byDepth : byProducts(a, b);
      });

    final biggest = brands.map(count).fold(1, max);
    final bubbles = [BrandBubble._(brand: root, radius: _rootRadius)];
    final byId = {root.id: bubbles.first};
    final hidden = brands.length - ordered.length;
    final around =
        ordered.where((b) => depth[b.id] == 1).length + (hidden > 0 ? 1 : 0);
    // A few are spread evenly, from the sides: the graph stays short. For
    // more, the golden angle does it, whatever their number.
    final step = around <= 6 ? 2 * pi / around : 2.39996;
    for (final (i, brand) in ordered.indexed) {
      final parent = byId[brand.parentId] ?? bubbles.first;
      final angle = parent == bubbles.first
          ? i * step
          // Away from the group
          : atan2(parent.y, parent.x) + (i.isOdd ? .5 : -.5);
      final distance = parent == bubbles.first ? 90.0 + i * 6 : 60.0;
      final bubble = BrandBubble._(
        brand: brand,
        parent: parent,
        radius: 30 + 11 * sqrt(count(brand) / biggest),
        x: parent.x + cos(angle) * distance,
        y: parent.y + sin(angle) * distance,
      );
      bubbles.add(bubble);
      byId[brand.id] = bubble;
    }
    if (hidden > 0) {
      bubbles.add(BrandBubble._(
        hidden: hidden,
        parent: bubbles.first,
        radius: _othersRadius,
        x: 20,
        y: 190,
      ));
    }

    _settle(bubbles, width);

    // From the center of the group to the top left corner
    double side(double Function(BrandBubble) at,
            double Function(double, double) pick) =>
        bubbles.map(at).reduce(pick);
    final left = side((b) => b.x - b.radius, min);
    final right = side((b) => b.x + b.radius, max);
    final top = side((b) => b.y - b.radius, min);
    final bottom = side((b) => b.y + b.radius, max);
    for (final bubble in bubbles) {
      bubble.x += width / 2 - (left + right) / 2;
      bubble.y += _margin - top;
    }
    return BrandGraphLayout._(bubbles, width, bottom - top + 2 * _margin);
  }

  /// The scanned brand (with the brands between it and the group), then the
  /// ones with the most products.
  static Set<int> _mainBrands(BrandNode root, List<BrandNode> brands,
      Comparator<BrandNode> byProducts, BrandNode scanned) {
    final byId = {for (final brand in brands) brand.id: brand};
    final shown = <int>{};
    BrandNode? node = byId[scanned.id];
    while (node != null && shown.add(node.id)) {
      node = byId[node.parentId];
    }
    final direct = brands.where((b) => b.parentId == root.id).toList()
      ..sort(byProducts);
    for (final brand in direct) {
      if (shown.length >= foldedCount) break;
      shown.add(brand.id);
    }
    return shown;
  }

  static void _settle(List<BrandBubble> bubbles, double width) {
    // After 500 steps, only moves apart those still touching
    var touching = true;
    for (var step = 0; step < 500 || touching && step < 3000; step++) {
      touching = false;
      for (final bubble in step < 500 ? bubbles.skip(1) : <BrandBubble>[]) {
        final parent = bubble.parent!;
        final dx = bubble.x - parent.x;
        final dy = bubble.y - parent.y;
        final distance = max(1.0, sqrt(dx * dx + dy * dy));
        final wanted = parent.radius + bubble.radius + _gap;
        final pull = (distance - wanted) / distance * .04;
        bubble.x -= dx * pull;
        bubble.y -= dy * pull;
      }
      for (var i = 0; i < bubbles.length; i++) {
        for (var j = i + 1; j < bubbles.length; j++) {
          final a = bubbles[i];
          final b = bubbles[j];
          final dx = b.x - a.x;
          var dy = b.y - a.y;
          // On a same line, one has to go around the other
          if (dy == 0 && i != 0) dy = .01;
          final distance = max(.01, sqrt(dx * dx + dy * dy));
          final overlap = a.radius + b.radius + (i == 0 ? 16 : 6) - distance;
          if (overlap <= 0) continue;
          // Less than the space left between them doesn't show
          if (overlap > 5) touching = true;
          // The group stays in place: the brand does all the way
          final push = overlap / distance * (i == 0 ? 1 : .5);
          if (i != 0) {
            a.x -= dx * push;
            a.y -= dy * push;
          }
          b.x += dx * push;
          b.y += dy * push;
        }
      }
      for (final bubble in bubbles.skip(1)) {
        final maxX = max(0.0, width / 2 - bubble.radius - _margin);
        bubble.x = bubble.x.clamp(-maxX, maxX);
      }
    }
  }
}
