import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../helpers/preference_helper.dart';
import '../../models/veganuary/veganuary_rat.dart';
import '../../services/auth_service.dart';
import '../../themes/app_colors.dart';

/// Makes the course's rat the avatar (on the account too when logged in).
Future<void> useVeganuaryRatAsAvatar() async {
  await PreferencesHelper.saveAvatar(VeganuaryRat.avatar);
  if (AuthService.isLoggedIn) {
    await AuthService.updateUser(avatar: VeganuaryRat.avatar);
  }
}

/// Week [week] just done: the rat as it was, the new item showing up big
/// in front of it, then going to its place on it (the rat itself popping
/// in, the first week). Straight to the end if the phone asks for fewer
/// animations.
class VeganuaryRatUnlock extends StatefulWidget {
  final int week;
  final double width;

  /// Once the item is on the rat (for a vibration).
  final VoidCallback? onDressed;

  const VeganuaryRatUnlock({
    super.key,
    required this.week,
    required this.width,
    this.onDressed,
  });

  @override
  State<VeganuaryRatUnlock> createState() => _VeganuaryRatUnlockState();
}

class _VeganuaryRatUnlockState extends State<VeganuaryRatUnlock>
    with SingleTickerProviderStateMixin {
  /// When the item reaches the rat, along the animation.
  static const double _landAt = 0.72;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _dressed = false;
  bool _started = false;

  late final Animation<double> _appear = _interval(0, 0.22, Curves.easeOutBack);
  late final Animation<double> _hold = _interval(0.22, 0.45);
  late final Animation<double> _fly =
      _interval(0.45, _landAt, Curves.easeInOutCubic);
  late final Animation<double> _swap = _interval(_landAt - 0.02, 0.8);
  late final Animation<double> _bounce = _interval(_landAt, 0.92);
  late final Animation<double> _pop = _interval(0, 0.6, Curves.elasticOut);
  late final Animation<double> _haloOut = _interval(0.3, 0.8);

  Animation<double> _interval(double begin, double end,
          [Curve curve = Curves.linear]) =>
      CurvedAnimation(
          parent: _controller, curve: Interval(begin, end, curve: curve));

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (!_dressed && _controller.value >= _landAt) {
        _dressed = true;
        widget.onDressed?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _dressed = true;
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
    final size = Size(widget.width, widget.width / VeganuaryRat.aspectRatio);
    final item = VeganuaryRat.item(widget.week);

    return Semantics(
      image: true,
      label: 'Badge du parcours : le rat de la semaine ${widget.week}',
      child: SizedBox.fromSize(
        size: size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) =>
              item == null ? _buildFirst(size) : _buildDressing(size, item),
        ),
      ),
    );
  }

  /// The first week: the rat pops in, a halo behind it.
  Widget _buildFirst(Size size) {
    return Stack(
      alignment: Alignment.center,
      children: [
        _halo(size, opacity: 1 - _haloOut.value),
        Positioned.fill(
          child: Transform.scale(
            scale: _pop.value,
            child:
                Image.asset(VeganuaryRat.image(widget.week), fit: BoxFit.fill),
          ),
        ),
      ],
    );
  }

  Widget _buildDressing(Size size, VeganuaryRatItem item) {
    final bounds = Rect.fromLTRB(
      item.bounds.left * size.width,
      item.bounds.top * size.height,
      item.bounds.right * size.width,
      item.bounds.bottom * size.height,
    );
    // Shown big at first: about 60% of the rat's width
    final big = 0.6 * size.width / math.max(bounds.width, bounds.height);
    final fly = _fly.value;
    final position = Offset.lerp(size.center(Offset.zero), bounds.center, fly)!;
    final scale = lerpDouble(big * _appear.value, 1, fly)!;
    // Wobbles a little while shown, as if pleased with itself
    final wobble = math.sin(_hold.value * math.pi * 4) * 0.08 * (1 - fly);
    final transform = Matrix4.identity()
      ..translateByDouble(position.dx, position.dy, 0, 1)
      ..rotateZ(wobble)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);

    final shown = _appear.value.clamp(0.0, 1.0) * (1 - fly);
    // A little jump when the item lands on it
    final jump = 1 + 0.06 * math.sin(math.pi * _bounce.value);
    final swap = _swap.value;

    return Stack(
      children: [
        Positioned.fill(
          child: Transform.scale(
            scale: jump,
            alignment: Alignment.bottomCenter,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Faded behind the item while it's shown. Kept under the
                // new one fading in (same rat, more dressed): not washed out
                Opacity(
                  opacity: swap < 1 ? 1 - 0.6 * shown : 0,
                  child: Image.asset(VeganuaryRat.image(widget.week - 1),
                      fit: BoxFit.fill),
                ),
                Opacity(
                  opacity: swap,
                  child: Image.asset(VeganuaryRat.image(widget.week),
                      fit: BoxFit.fill),
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(child: Center(child: _halo(size, opacity: shown))),
        // Over the rat once landed: the new rat, faded in, has it too
        if (swap < 1)
          Positioned.fill(
            child: Opacity(
              opacity: 1 - swap,
              child: Transform(
                transform: transform,
                child: Image.asset(item.image, fit: BoxFit.fill),
              ),
            ),
          ),
      ],
    );
  }

  Widget _halo(Size size, {required double opacity}) {
    return IgnorePointer(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Container(
          width: size.width * 0.8,
          height: size.width * 0.8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                kAccentYellow.withValues(alpha: 0.45),
                kAccentYellow.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
