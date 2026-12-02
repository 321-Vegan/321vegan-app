import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../models/veganuary/veganuary_rat.dart';

/// A day of the first week just done, before the rat is out: the box it's
/// in. The first day it falls and lands; the next ones it shakes, something
/// stirring inside, and shows what's new (an eye, a heart, a nose...).
/// Straight to the end if the phone asks for fewer animations.
class VeganuaryRatBox extends StatefulWidget {
  /// The day of the week, from 0 (see [VeganuaryRat.box]).
  final int stage;
  final double height;

  /// Once it lands or shows what's new (for a vibration).
  final VoidCallback? onRevealed;

  const VeganuaryRatBox({
    super.key,
    required this.stage,
    required this.height,
    this.onRevealed,
  });

  @override
  State<VeganuaryRatBox> createState() => _VeganuaryRatBoxState();
}

class _VeganuaryRatBoxState extends State<VeganuaryRatBox>
    with SingleTickerProviderStateMixin {
  /// When it lands (the first day) or shows what's new, along the
  /// animation.
  static const double _revealAt = 0.45;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _arrives ? 1300 : 1600),
  );
  bool _revealed = false;
  bool _started = false;

  bool get _arrives => widget.stage == 0;

  // The first day: falls, then squashes as it lands
  late final Animation<double> _fadeIn = _interval(0, 0.12);
  late final Animation<double> _fall = _interval(0, _revealAt, Curves.easeIn);
  late final Animation<double> _land = _interval(_revealAt, 1);
  // The next days: shakes, then pops with what's new
  late final Animation<double> _shake = _interval(0.05, _revealAt);
  late final Animation<double> _swap = _interval(_revealAt, _revealAt + 0.06);
  late final Animation<double> _pop =
      _interval(_revealAt, 1, Curves.elasticOut);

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
    final size = Size(widget.height * VeganuaryRat.aspectRatio, widget.height);
    return SizedBox.fromSize(
      size: size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) =>
            _arrives ? _buildArrival(size) : _buildStirring(size),
      ),
    );
  }

  /// The first day: drops from above and squashes as it lands, a bounce
  /// or two.
  Widget _buildArrival(Size size) {
    final land = _land.value;
    final squash = 0.14 * (1 - land) * math.sin(land * math.pi * 3);
    return Opacity(
      opacity: _fadeIn.value,
      child: Transform.translate(
        offset: Offset(0, -0.8 * size.height * (1 - _fall.value)),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(1 + 0.6 * squash, 1 - squash, 1),
          child: Image.asset(VeganuaryRat.box(0), fit: BoxFit.fill),
        ),
      ),
    );
  }

  /// The next days: yesterday's box shakes and hops, then today's pops
  /// in its place.
  Widget _buildStirring(Size size) {
    final shake = _shake.value;
    // Strongest halfway, still at both ends
    final strength = math.sin(math.pi * shake);
    final angle = 0.05 * strength * math.sin(shake * math.pi * 10);
    final hop =
        0.025 * size.height * strength * math.sin(shake * math.pi * 5).abs();
    final scale =
        _controller.value >= _revealAt ? lerpDouble(1.12, 1, _pop.value)! : 1.0;
    final swap = _swap.value;
    final transform = Matrix4.identity()
      ..rotateZ(angle)
      ..scaleByDouble(scale, scale, 1, 1);

    return Transform.translate(
      offset: Offset(0, -hop),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: transform,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Kept under the new one fading in (same box): not washed out
            if (swap < 1)
              Image.asset(VeganuaryRat.box(widget.stage - 1), fit: BoxFit.fill),
            Opacity(
              opacity: swap,
              child:
                  Image.asset(VeganuaryRat.box(widget.stage), fit: BoxFit.fill),
            ),
          ],
        ),
      ),
    );
  }
}
