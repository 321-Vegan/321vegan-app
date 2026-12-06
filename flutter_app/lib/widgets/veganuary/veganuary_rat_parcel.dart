import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../models/veganuary/veganuary_rat.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';

/// The rat next to a box (the one it came out of as the first week ends,
/// the parcels of the next ones): where each one is in a scene of a given
/// size.
abstract final class VeganuaryRatScene {
  /// Width / height: the box the rat came out of right next to it.
  static const double aspectRatio = 1.6;

  /// The next weeks, the other way round (see [parcel]): wider, the bigger
  /// rat's nose not against the parcel.
  static const double parcelAspectRatio = 1.8;

  /// The rat, on the left.
  static Rect rat(Size size) {
    final ratSize =
        Size(0.8 * size.height * VeganuaryRat.aspectRatio, 0.8 * size.height);
    return Offset(0, size.height - ratSize.height) & ratSize;
  }

  /// The box, on the right, a little bigger (closer).
  static Rect box(Size size) {
    final boxSize =
        Size(0.92 * size.height * VeganuaryRat.aspectRatio, 0.92 * size.height);
    return Offset(size.width - boxSize.width, size.height - boxSize.height) &
        boxSize;
  }

  /// The next weeks: the parcel on the left, as big as [box], a little
  /// lower (its bottom on the scene's, the image's margin below it)...
  static Rect parcel(Size size) {
    final box = VeganuaryRatScene.box(size);
    return box.translate(-box.left, 0.04 * size.height);
  }

  /// ... and the rat on the right, facing it, bigger than the first week.
  static Rect ratByParcel(Size size) {
    final ratSize =
        Size(0.9 * size.height * VeganuaryRat.aspectRatio, 0.9 * size.height);
    return Offset(size.width - ratSize.width, size.height - ratSize.height) &
        ratSize;
  }

  /// The middle of the box's hole (see [VeganuaryRat.boxHole]).
  static Offset hole(Rect box) {
    final center = VeganuaryRat.boxHole.center;
    return box.topLeft + Offset(center.dx * box.width, center.dy * box.height);
  }
}

/// A day of the course just done, from the second week on (see
/// [VeganuaryRat.inParcel]): a parcel next to the rat, which gets a post
/// stamp each day. The first day it falls and lands, its first one on it;
/// the next ones a stamp comes down on it, the rat jumping when it hits.
/// The last day, it vanishes and the week's item shows up in its place
/// (see `VeganuaryRatUnlock`). Straight to the end if the phone asks for fewer
/// animations.
class VeganuaryRatParcel extends StatefulWidget {
  /// The rat waiting next to it.
  final int week;

  /// The day of the week, from 0: as many stamps on the parcel, plus
  /// today's.
  final int stage;
  final double height;

  /// Once the parcel lands or the stamp hits it (for a vibration).
  final VoidCallback? onRevealed;

  const VeganuaryRatParcel({
    super.key,
    required this.week,
    required this.stage,
    required this.height,
    this.onRevealed,
  });

  @override
  State<VeganuaryRatParcel> createState() => _VeganuaryRatParcelState();
}

class _VeganuaryRatParcelState extends State<VeganuaryRatParcel>
    with SingleTickerProviderStateMixin {
  /// When the parcel lands (the first day) or the stamp hits it, along the
  /// animation.
  static const double _revealAt = 0.45;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _arrives ? 1300 : 1400),
  );
  bool _revealed = false;
  bool _started = false;

  bool get _arrives => widget.stage == 0;

  // The first day: falls, then squashes as it lands
  late final Animation<double> _fadeIn = _interval(0, 0.12);
  late final Animation<double> _fall = _interval(0, _revealAt, Curves.easeIn);
  // The next days: the stamp comes down
  late final Animation<double> _press =
      _interval(0.1, _revealAt, Curves.easeIn);
  late final Animation<double> _impact = _interval(_revealAt, 1);
  late final Animation<double> _hop =
      _interval(_revealAt, 0.75, Curves.easeOut);

  Animation<double> _interval(double begin, double end,
          [Curve curve = Curves.linear]) =>
      CurvedAnimation(
          parent: _controller, curve: Interval(begin, end, curve: curve));

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (!_revealed && _controller.value >= _revealAt) {
        _revealed = true;
        widget.onRevealed?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _revealed = true;
      _controller.value = 1;
      return;
    }
    // Once the page has slid in
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = Size(
        widget.height * VeganuaryRatScene.parcelAspectRatio, widget.height);
    final stamps = (widget.stage + 1).clamp(1, VeganuaryRat.stamps);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox.fromSize(
        size: size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final impact = _impact.value;
            // Squashed as it lands, or by the blow: a bounce or two
            final squash = (_arrives ? 0.14 : 0.05) *
                (1 - impact) *
                math.sin(impact * math.pi * 3);
            // The rat jumps, startled
            final hop = 0.07 * size.height * math.sin(math.pi * _hop.value);
            Widget box = Transform(
              alignment: Alignment.bottomCenter,
              transform:
                  Matrix4.diagonal3Values(1 + 0.6 * squash, 1 - squash, 1),
              child: VeganuaryStampedBox(
                stamps: stamps,
                // Posted: its first stamp on it already
                landing: _arrives ? 1 : _press.value,
              ),
            );
            if (_arrives) {
              box = Opacity(
                opacity: _fadeIn.value,
                child: Transform.translate(
                  offset: Offset(0, -0.8 * size.height * (1 - _fall.value)),
                  child: box,
                ),
              );
            }
            return Stack(
              // Falling from above it, the first day
              clipBehavior: Clip.none,
              children: [
                Positioned.fromRect(
                  rect: VeganuaryRatScene.parcel(size),
                  child: box,
                ),
                Positioned.fromRect(
                  rect: VeganuaryRatScene.ratByParcel(size),
                  child: Transform.translate(
                    offset: Offset(0, -hop),
                    child: Image.asset(VeganuaryRat.ratBefore(widget.week),
                        fit: BoxFit.fill),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A week's parcel ([VeganuaryRat.closedBox]), [stamps] of its post stamps
/// on it; the last one coming down while [landing] is under 1.
class VeganuaryStampedBox extends StatelessWidget {
  final int stamps;
  final double landing;

  const VeganuaryStampedBox({
    super.key,
    required this.stamps,
    this.landing = 1,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _StampsPainter(count: stamps, landing: landing),
      child: Image.asset(VeganuaryRat.closedBox, fit: BoxFit.fill),
    );
  }
}

enum _StampKind { postmark, fragile, byTrain, thisWayUp, seal, urgent }

/// The box's sides the stamps go on (see [VeganuaryRat.boxFront] and
/// [VeganuaryRat.boxSide]), flat, before their perspective: their size, in
/// the stamps' units.
enum _Face {
  front(Size(90, 100), VeganuaryRat.boxFront),
  side(Size(160, 100), VeganuaryRat.boxSide);

  final Size size;
  final List<Offset> corners;

  const _Face(this.size, this.corners);
}

/// A stamp on a side of the box: [center] in its units, its size before
/// [angle].
class _Stamp {
  final _StampKind kind;
  final Color ink;
  final _Face face;
  final Offset center;
  final double angle;
  final Size size;

  const _Stamp(
      this.kind, this.ink, this.face, this.center, this.angle, this.size);
}

/// The same every week, in the order they come, one a day, from one side
/// to the other (the front, the closest, gets the biggest).
const List<_Stamp> _stamps = [
  _Stamp(_StampKind.postmark, kStampInkBlack, _Face.side, Offset(84, 28), -0.06,
      Size(86, 38)),
  _Stamp(_StampKind.fragile, kStampInkRed, _Face.front, Offset(47, 24), -0.1,
      Size(74, 24)),
  _Stamp(_StampKind.byTrain, kStampInkBlue, _Face.side, Offset(124, 70), -0.12,
      Size(46, 30)),
  _Stamp(_StampKind.seal, kLogoGreen, _Face.front, Offset(30, 60), 0.2,
      Size(40, 40)),
  _Stamp(_StampKind.thisWayUp, kStampInkBlack, _Face.side, Offset(48, 76), 0.07,
      Size(30, 32)),
  _Stamp(_StampKind.urgent, kStampInkViolet, _Face.front, Offset(58, 84), -0.16,
      Size(56, 20)),
];

class _StampsPainter extends CustomPainter {
  final int count;
  final double landing;

  _StampsPainter({required int count, required this.landing})
      : count = count.clamp(0, _stamps.length),
        assert(_stamps.length == VeganuaryRat.stamps);

  /// Drawn once each: the same every frame.
  static final List<ui.Picture?> _pictures = List.filled(_stamps.length, null);

  @override
  void paint(Canvas canvas, Size size) {
    for (final face in _Face.values) {
      final corners = [
        for (final corner in face.corners)
          Offset(corner.dx * size.width, corner.dy * size.height),
      ];
      canvas.save();
      canvas.transform(_rectToQuad(face.size, corners).storage);
      // Not past its edges
      canvas.clipRect(Offset.zero & face.size);
      for (var i = 0; i < count; i++) {
        if (_stamps[i].face == face) {
          _paintStamp(canvas, i, i == count - 1 ? landing : 1);
        }
      }
      canvas.restore();
    }
  }

  void _paintStamp(Canvas canvas, int index, double pressed) {
    final stamp = _stamps[index];
    pressed = pressed.clamp(0.0, 1.0);
    if (pressed == 0) return;
    canvas.save();
    canvas.translate(stamp.center.dx, stamp.center.dy);
    canvas.rotate(stamp.angle);
    // Coming down: bigger and fainter until it hits
    final scale = lerpDouble(1.8, 1, pressed)!;
    canvas.scale(scale);
    final picture = _pictures[index] ??= _record(stamp, index);
    if (pressed < 1) {
      // Only its opacity counts
      canvas.saveLayer(
        Rect.fromCenter(
            center: Offset.zero,
            width: stamp.size.width + 4,
            height: stamp.size.height + 4),
        Paint()..color = Color.fromRGBO(0, 0, 0, pressed),
      );
      canvas.drawPicture(picture);
      canvas.restore();
    } else {
      canvas.drawPicture(picture);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StampsPainter old) =>
      old.count != count || old.landing != landing;

  /// The stamp at the origin, its ink worn in places.
  static ui.Picture _record(_Stamp stamp, int seed) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final bounds = Rect.fromCenter(
        center: Offset.zero,
        width: stamp.size.width + 2,
        height: stamp.size.height + 2);
    // Ink soaking into the cardboard: darker, not over it. Only its
    // opacity counts
    canvas.saveLayer(
      bounds,
      Paint()
        ..color = const Color.fromRGBO(0, 0, 0, 0.88)
        ..blendMode = BlendMode.multiply,
    );
    final ink = _Ink(canvas, stamp.ink);
    final w = stamp.size.width;
    final h = stamp.size.height;
    switch (stamp.kind) {
      case _StampKind.postmark:
        ink.postmark(w, h);
      case _StampKind.fragile:
        ink.frame(w, h, radius: 2);
        ink.glass(Rect.fromLTWH(-w / 2 + 4, -h / 2 + 4, 0.16 * w, h - 8));
        ink.word(
            'FRAGILE',
            Rect.fromLTRB(
                -w / 2 + 0.16 * w + 7, -h / 2 + 5, w / 2 - 4, h / 2 - 5));
      case _StampKind.byTrain:
        ink.frame(w, h, radius: 3, twice: true);
        ink.word('PAR', Rect.fromLTRB(-w / 2 + 6, -h / 2 + 4.5, w / 2 - 6, -1));
        ink.word(
            'TRAIN', Rect.fromLTRB(-w / 2 + 5, 1.5, w / 2 - 5, h / 2 - 4.5));
      case _StampKind.thisWayUp:
        ink.frame(w, h, radius: 2);
        ink.thisWayUp(w, h);
      case _StampKind.seal:
        ink.seal(w / 2);
      case _StampKind.urgent:
        ink.frame(w, h, radius: 1, width: 2.4);
        ink.word('URGENT',
            Rect.fromLTRB(-w / 2 + 5, -h / 2 + 4, w / 2 - 5, h / 2 - 4));
    }
    // Specks where the ink didn't take
    final random = math.Random(seed + 1);
    final eraser = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < w * h / 30; i++) {
      eraser.color = Color.fromRGBO(0, 0, 0, 0.4 + 0.6 * random.nextDouble());
      canvas.drawCircle(
        Offset(
            (random.nextDouble() - 0.5) * w, (random.nextDouble() - 0.5) * h),
        0.25 + 0.7 * random.nextDouble(),
        eraser,
      );
    }
    canvas.restore();
    return recorder.endRecording();
  }

  /// Maps a [from] rectangle at the origin onto [to] (top left, top right,
  /// bottom right, bottom left): a perspective, if it isn't a parallelogram.
  static Matrix4 _rectToQuad(Size from, List<Offset> to) {
    final [p0, p1, p2, p3] = to;
    final dx1 = p1.dx - p2.dx, dx2 = p3.dx - p2.dx;
    final dx3 = p0.dx - p1.dx + p2.dx - p3.dx;
    final dy1 = p1.dy - p2.dy, dy2 = p3.dy - p2.dy;
    final dy3 = p0.dy - p1.dy + p2.dy - p3.dy;
    final det = dx1 * dy2 - dx2 * dy1;
    final g = (dx3 * dy2 - dx2 * dy3) / det;
    final h = (dx1 * dy3 - dx3 * dy1) / det;
    // The unit square onto the quad, once [from] is brought down to it
    final sx = 1 / from.width, sy = 1 / from.height;
    return Matrix4(
      (p1.dx - p0.dx + g * p1.dx) * sx, (p1.dy - p0.dy + g * p1.dy) * sx, 0, //
      g * sx,
      (p3.dx - p0.dx + h * p3.dx) * sy, (p3.dy - p0.dy + h * p3.dy) * sy, 0, //
      h * sy,
      0, 0, 1, 0, //
      p0.dx, p0.dy, 0, 1,
    );
  }
}

/// Draws a stamp's parts in one ink, around the origin.
class _Ink {
  final Canvas canvas;
  final Color color;

  _Ink(this.canvas, this.color);

  /// Text laid out at this size, then scaled.
  static const double _fontSize = 20;

  /// Height of Baloo 2's capitals, for [_fontSize].
  static const double _capHeight = 0.66 * _fontSize;

  Paint get _fill => Paint()..color = color;

  Paint _stroke(double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  TextPainter _text(String text) => TextPainter(
        text: TextSpan(
          text: text,
          style: AppTextStyles.baloo33.copyWith(
            fontSize: _fontSize,
            height: 1,
            letterSpacing: 0.4,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  /// [text]'s capitals, as big as fits in [box], in its middle.
  void word(String text, Rect box) {
    final painter = _text(text);
    final scale = math.min(box.width / painter.width, box.height / _capHeight);
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    canvas.scale(scale);
    _paintCentered(painter);
    canvas.restore();
    painter.dispose();
  }

  /// Its capitals' middle at the origin.
  void _paintCentered(TextPainter painter) {
    final baseline =
        painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.paint(
        canvas, Offset(-painter.width / 2, _capHeight / 2 - baseline));
  }

  /// [text] around a circle of [radius], its capitals [size] high: over the
  /// top, or under the bottom, read from left to right all the same.
  void ringText(String text, double radius, double size,
      {bool bottom = false}) {
    final scale = size / _capHeight;
    final glyphs = [for (final char in text.split('')) _text(char)];
    final total =
        glyphs.fold(0.0, (sum, glyph) => sum + glyph.width) * scale / radius;
    // Clockwise over the top, the other way under the bottom
    final direction = bottom ? -1 : 1;
    var angle = -direction * total / 2;
    for (final glyph in glyphs) {
      final half = direction * glyph.width * scale / 2 / radius;
      angle += half;
      canvas.save();
      canvas.rotate(angle);
      canvas.translate(0, bottom ? radius : -radius);
      canvas.scale(scale);
      _paintCentered(glyph);
      canvas.restore();
      angle += half;
      glyph.dispose();
    }
  }

  /// A rectangle [w] × [h] around the origin, a thinner one inside with
  /// [twice].
  void frame(double w, double h,
      {double radius = 2, double width = 1.8, bool twice = false}) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset.zero, width: w - width, height: h - width),
        Radius.circular(radius),
      ),
      _stroke(width),
    );
    if (twice) {
      final inset = width + 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset.zero, width: w - 2 * inset, height: h - 2 * inset),
          Radius.circular(math.max(0, radius - inset / 2)),
        ),
        _stroke(0.8),
      );
    }
  }

  /// The post office's round stamp, its date a paw print, and its waves
  /// on the right.
  void postmark(double w, double h) {
    final radius = h / 2 - 1;
    final center = Offset(-w / 2 + radius + 1, 0);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.drawCircle(Offset.zero, radius, _stroke(1.8));
    canvas.drawCircle(Offset.zero, radius * 0.6, _stroke(0.9));
    final ring = radius * 0.8;
    ringText('321 VEGAN', ring, radius * 0.17);
    ringText('PARCOURS', ring, radius * 0.17, bottom: true);
    paw(radius * 0.42);
    canvas.restore();

    final waves = _stroke(1.5)..strokeCap = StrokeCap.round;
    final left = center.dx + radius + 2;
    for (var i = 0; i < 5; i++) {
      final y = (i - 2) * (h - 6) / 4;
      final path = Path()..moveTo(left, y);
      for (var x = left; x <= w / 2; x += 1) {
        path.lineTo(
            x, y + 1.6 * math.sin((x - left) / (w / 2 - left) * 3 * math.pi));
      }
      canvas.drawPath(path, waves);
    }
  }

  /// A paw print, [size] wide.
  void paw(double size) {
    final s = size / 10;
    final fill = _fill;
    canvas.drawOval(
        Rect.fromCenter(center: Offset(0, 2 * s), width: 6 * s, height: 5 * s),
        fill);
    for (final toe in const [
      Offset(-4.3, -1.6),
      Offset(-1.6, -4.2),
      Offset(1.6, -4.2),
      Offset(4.3, -1.6),
    ]) {
      canvas.drawOval(
          Rect.fromCenter(center: toe * s, width: 2.6 * s, height: 3.2 * s),
          fill);
    }
  }

  /// The 321 Vegan stamp: round, a heart in the middle.
  void seal(double radius) {
    canvas.drawCircle(Offset.zero, radius - 1.1, _stroke(2.2));
    canvas.drawCircle(Offset.zero, radius * 0.6, _stroke(0.9));
    final ring = radius * 0.8;
    ringText('321 VEGAN', ring, radius * 0.17);
    ringText('AVEC AMOUR', ring, radius * 0.17, bottom: true);
    final s = radius * 0.85;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0.4 * s)
        ..cubicTo(
            -0.5 * s, 0.05 * s, -0.55 * s, -0.35 * s, -0.27 * s, -0.42 * s)
        ..cubicTo(-0.12 * s, -0.46 * s, -0.03 * s, -0.38 * s, 0, -0.28 * s)
        ..cubicTo(0.03 * s, -0.38 * s, 0.12 * s, -0.46 * s, 0.27 * s, -0.42 * s)
        ..cubicTo(0.55 * s, -0.35 * s, 0.5 * s, 0.05 * s, 0, 0.4 * s)
        ..close(),
      _fill,
    );
  }

  /// A stemmed glass, as on fragile parcels, in [box].
  void glass(Rect box) {
    final s = math.min(box.width / 10, box.height / 15);
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    canvas.drawPath(
      Path()
        ..moveTo(-4 * s, -7.5 * s)
        ..lineTo(4 * s, -7.5 * s)
        ..cubicTo(4 * s, -2.5 * s, 2.4 * s, 0, 0, 0)
        ..cubicTo(-2.4 * s, 0, -4 * s, -2.5 * s, -4 * s, -7.5 * s)
        ..close(),
      _fill,
    );
    canvas.drawLine(Offset.zero, Offset(0, 6 * s), _stroke(1.1 * s));
    canvas.drawLine(Offset(-3 * s, 6.6 * s), Offset(3 * s, 6.6 * s),
        _stroke(1.3 * s)..strokeCap = StrokeCap.round);
    canvas.restore();
  }

  /// Two arrows up over a line: this way up.
  void thisWayUp(double w, double h) {
    final s = math.min(w, h) / 20;
    final fill = _fill;
    for (final x in [-3.6 * s, 3.6 * s]) {
      canvas.drawRect(
          Rect.fromLTRB(x - 0.9 * s, -3.5 * s, x + 0.9 * s, 4.5 * s), fill);
      canvas.drawPath(
        Path()
          ..moveTo(x - 3 * s, -3 * s)
          ..lineTo(x, -7.5 * s)
          ..lineTo(x + 3 * s, -3 * s)
          ..close(),
        fill,
      );
    }
    canvas.drawRect(Rect.fromLTRB(-7.5 * s, 6 * s, 7.5 * s, 7.8 * s), fill);
  }
}
