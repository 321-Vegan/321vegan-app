import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/brand_graph_layout.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/brand_tree.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

/// The brands of a group around it, to move and zoom with two fingers: one
/// scrolls the page around. A big group shows its main brands, then all of
/// them on tap.
class BrandGraph extends StatefulWidget {
  /// See [BrandTree.membersOf].
  final List<BrandNode> members;

  /// Number of products by brand id.
  final Map<int, int> products;
  final BrandNode scanned;

  const BrandGraph({
    super.key,
    required this.members,
    required this.products,
    required this.scanned,
  });

  @override
  State<BrandGraph> createState() => _BrandGraphState();
}

class _BrandGraphState extends State<BrandGraph> {
  /// In points of the mockup, like the layout. A folded graph is never taller.
  static const double _maxHeight = 420;
  static const double _maxScale = 3;

  bool _unfolded = false;

  /// Kept: only computed again for another width or once unfolded.
  BrandGraphLayout? _layout;
  double? _width;

  /// What is seen of the graph: its scale, and where its top left corner is.
  final _view = ValueNotifier((scale: 1.0, offset: Offset.zero));
  double _lastScale = 1;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  BrandGraphLayout _layoutFor(double width) {
    if (_width != width) _layout = null;
    _width = width;
    return _layout ??= _computeLayout(width);
  }

  BrandGraphLayout _computeLayout(double width) {
    BrandGraphLayout compute(double width) => BrandGraphLayout(
          members: widget.members,
          products: widget.products,
          scanned: widget.scanned,
          unfolded: _unfolded,
          width: width,
        );
    final layout = compute(width);
    if (layout.height <= _maxHeight) return layout;
    // Too many brands: spread as wide as tall, to be seen whole from further
    return compute(width * sqrt(layout.height / _maxHeight));
  }

  void _move(ScaleUpdateDetails details, Size size, Size canvas, double fit) {
    if (details.pointerCount < 2) return;
    final (:scale, :offset) = _view.value;
    final newScale =
        (scale * details.scale / _lastScale).clamp(fit, max(fit, _maxScale));
    _lastScale = details.scale;
    // What is under the fingers follows them
    final focal = details.localFocalPoint;
    final moved =
        focal - (focal - details.focalPointDelta - offset) * (newScale / scale);
    // The middle is never empty: the graph can't be lost
    _view.value = (
      scale: newScale.toDouble(),
      offset: Offset(
        moved.dx
            .clamp(size.width / 2 - canvas.width * newScale, size.width / 2),
        moved.dy
            .clamp(size.height / 2 - canvas.height * newScale, size.height / 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The layout is in points of the mockup, 3 pixels each
    final unit = 3.r;
    return LayoutBuilder(builder: (context, constraints) {
      final isNew = _layout == null || _width != constraints.maxWidth / unit;
      final layout = _layoutFor(constraints.maxWidth / unit);
      final canvas = Size(layout.width, layout.height) * unit;
      final fit = min(1.0, constraints.maxWidth / canvas.width);
      final size = Size(constraints.maxWidth, canvas.height * fit);
      if (isNew) _view.value = (scale: fit, offset: Offset.zero);
      return Column(
        children: [
          RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            gestures: {
              _TwoFingersRecognizer:
                  GestureRecognizerFactoryWithHandlers<_TwoFingersRecognizer>(
                _TwoFingersRecognizer.new,
                (recognizer) => recognizer
                  ..onStart = ((_) => _lastScale = 1)
                  ..onUpdate = (details) => _move(details, size, canvas, fit),
              ),
            },
            child: SizedBox.fromSize(
              size: size,
              child: ClipRect(
                child: ValueListenableBuilder(
                  valueListenable: _view,
                  builder: (_, view, child) => Stack(
                    children: [
                      Positioned(
                        left: view.offset.dx,
                        top: view.offset.dy,
                        width: canvas.width,
                        height: canvas.height,
                        child: Transform.scale(
                          scale: view.scale,
                          alignment: Alignment.topLeft,
                          child: child,
                        ),
                      ),
                    ],
                  ),
                  child: _buildGraph(layout, unit),
                ),
              ),
            ),
          ),
          if (_unfolded) ...[
            SizedBox(height: 24.h),
            // Of no use with a screen reader, which reads every brand
            ExcludeSemantics(
              child: Text(
                context.l10n.brandGroupMove,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: Colors.grey[600]),
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _buildGraph(BrandGraphLayout layout, double unit) {
    final primary = Theme.of(context).colorScheme.primary;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _ArmsPainter(
              bubbles: layout.bubbles,
              unit: unit,
              scannedId: widget.scanned.id,
              color: Color.lerp(Colors.white, primary, 0.4)!,
            ),
          ),
        ),
        for (final bubble in layout.bubbles)
          Positioned.fromRect(
            rect: Rect.fromCircle(
              center: Offset(bubble.x, bubble.y) * unit,
              radius: bubble.radius * unit,
            ),
            child: bubble.brand == null
                ? _buildOthers(bubble, unit, primary)
                : _buildBrand(bubble, bubble.brand!, unit, primary),
          ),
      ],
    );
  }

  Widget _buildBrand(
      BrandBubble bubble, BrandNode brand, double unit, Color primary) {
    final isRoot = bubble.parent == null;
    final isScanned = brand.id == widget.scanned.id;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        brand.name,
        context.l10n.brandGroupProducts(widget.products[brand.id] ?? 0),
        if (isScanned) context.l10n.brandGroupScanned,
      ].join(', '),
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.all((isRoot ? 9 : 6) * unit),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isRoot
              ? primary
              : isScanned
                  ? kSecondaryTag
                  : Colors.white,
          border: Border.all(
            color: isScanned
                ? kAccentYellow
                : isRoot
                    ? primary
                    : kBorderDefault,
            width: (isScanned ? 3 : 1.5) * unit,
          ),
        ),
        // Shrinks to stay in the circle
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            bubbleLines(brand.name),
            textAlign: TextAlign.center,
            style: (isRoot ? AppTextStyles.baloo17 : AppTextStyles.bodyBold13)
                .copyWith(
              color: isRoot ? Colors.white : kTextPrimary,
              height: 1.05,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOthers(BrandBubble bubble, double unit, Color primary) {
    return TapArea(
      onTap: () => setState(() {
        _unfolded = true;
        _layout = null;
      }),
      label: context.l10n.brandGroupShowOthers(bubble.hidden),
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.all(6 * unit),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(Colors.white, primary, 0.15),
          border: Border.all(color: primary, width: 1.5 * unit),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('+${bubble.hidden}',
                  style: AppTextStyles.baloo17.copyWith(color: primary)),
              Text(context.l10n.brandGroupOthers,
                  style: AppTextStyles.bodyMedium11.copyWith(color: primary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two fingers are for the graph, at once. A single one never is, so that it
/// scrolls the page.
class _TwoFingersRecognizer extends ScaleGestureRecognizer {
  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent) resolve(GestureDisposition.accepted);
  }

  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted && pointerCount < 2) return;
    super.resolve(disposition);
  }
}

/// A brand's name on several short lines, to fill a circle.
String bubbleLines(String name) {
  final lines = <String>[];
  for (final word in name.split(' ')) {
    if (lines.isNotEmpty && lines.last.length + word.length < 9) {
      lines.last += ' $word';
    } else {
      lines.add(word);
    }
  }
  return lines.join('\n');
}

/// The arms: thick at the group, thin at the brand, slightly bent.
class _ArmsPainter extends CustomPainter {
  final List<BrandBubble> bubbles;
  final double unit;
  final int scannedId;
  final Color color;

  const _ArmsPainter({
    required this.bubbles,
    required this.unit,
    required this.scannedId,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    bool isScanned(BrandBubble bubble) => bubble.brand?.id == scannedId;
    // The scanned one over the others
    final ordered = [
      ...bubbles.where((bubble) => !isScanned(bubble)),
      ...bubbles.where(isScanned),
    ];
    for (final (i, bubble) in ordered.indexed) {
      final parent = bubble.parent;
      if (parent == null) continue;
      final from = Offset(parent.x, parent.y) * unit;
      final to = Offset(bubble.x, bubble.y) * unit;
      final delta = to - from;
      if (delta.distance == 0) continue;
      final side = Offset(-delta.dy, delta.dx) / delta.distance;
      final start = side * (parent.parent == null ? 9 : 5) * unit;
      final middle = start * 0.6;
      final end = side * 2 * unit;
      final bend =
          from + delta / 2 + side * delta.distance * (i.isOdd ? .16 : -.16);
      canvas.drawPath(
        Path()
          ..moveTo(from.dx + start.dx, from.dy + start.dy)
          ..quadraticBezierTo(bend.dx + middle.dx, bend.dy + middle.dy,
              to.dx + end.dx, to.dy + end.dy)
          ..lineTo(to.dx - end.dx, to.dy - end.dy)
          ..quadraticBezierTo(bend.dx - middle.dx, bend.dy - middle.dy,
              from.dx - start.dx, from.dy - start.dy)
          ..close(),
        Paint()..color = isScanned(bubble) ? kAccentYellow : color,
      );
    }
  }

  @override
  bool shouldRepaint(_ArmsPainter old) =>
      old.bubbles != bubbles || old.color != color;
}
