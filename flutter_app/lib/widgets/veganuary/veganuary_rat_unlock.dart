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
/// in front of it, then going to its place on it. The first week, the rat
/// jumps out of the box it was in all week (see [VeganuaryRat.box]) and
/// lands next to it. Straight to the end if the phone asks for fewer
/// animations.
class VeganuaryRatUnlock extends StatefulWidget {
  final int week;

  /// Its width follows: the rat's, or wider the first week (the box next
  /// to it). Shrinks to fit a narrow screen.
  final double height;

  /// Once the item is on the rat, or the rat out of its box (for a
  /// vibration).
  final VoidCallback? onDressed;

  /// Once the animation is over (right away if the phone asks for fewer
  /// animations): for the badge's sheet.
  final VoidCallback? onFinished;

  const VeganuaryRatUnlock({
    super.key,
    required this.week,
    required this.height,
    this.onDressed,
    this.onFinished,
  });

  @override
  State<VeganuaryRatUnlock> createState() => _VeganuaryRatUnlockState();
}

class _VeganuaryRatUnlockState extends State<VeganuaryRatUnlock>
    with SingleTickerProviderStateMixin {
  /// When the item reaches the rat (the rat its spot, the first week),
  /// along the animation.
  static const double _landAt = 0.72;

  /// The first week's scene, the rat next to its box: width / height.
  static const double _outOfBoxAspectRatio = 1.6;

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
  // The first week: the box shakes, the rat wriggling out, then jumps
  late final Animation<double> _shake = _interval(0, 0.42);
  late final Animation<double> _out = _interval(0.42, 0.47);
  late final Animation<double> _leap = _interval(0.45, _landAt);
  late final Animation<double> _haloIn = _interval(_landAt - 0.05, 1);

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
      // Not while building
      WidgetsBinding.instance.addPostFrameCallback((_) => _finished());
      return;
    }
    // Once the page has slid in
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _controller.forward().then((_) => _finished());
    });
  }

  void _finished() {
    if (mounted) widget.onFinished?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = VeganuaryRat.item(widget.week);
    final size = Size(
      widget.height *
          (item == null ? _outOfBoxAspectRatio : VeganuaryRat.aspectRatio),
      widget.height,
    );

    return Semantics(
      image: true,
      label: item == null
          ? 'Badge du parcours : le rat, sorti de sa boîte'
          : 'Badge du parcours : le rat de la semaine ${widget.week}',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox.fromSize(
          size: size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => item == null
                ? _buildOutOfBox(size)
                : _buildDressing(size, item),
          ),
        ),
      ),
    );
  }

  /// The first week: the box the rat was peeking out of shakes, the rat
  /// jumps out of its hole and lands next to it, a halo behind it.
  Widget _buildOutOfBox(Size size) {
    final height = size.height;
    final boxSize =
        Size(0.92 * height * VeganuaryRat.aspectRatio, 0.92 * height);
    final box =
        Offset(size.width - boxSize.width, height - boxSize.height) & boxSize;
    final ratSize = Size(0.8 * height * VeganuaryRat.aspectRatio, 0.8 * height);
    final spot = Offset(0, height - ratSize.height) & ratSize;
    const hole = VeganuaryRat.boxHole;
    final holeCenter = box.topLeft +
        Offset(hole.center.dx * box.width, hole.center.dy * box.height);

    final shake = _shake.value;
    final angle =
        0.04 * math.sin(math.pi * shake) * math.sin(shake * math.pi * 10);
    final out = _out.value;
    // From the hole to its spot, in an arc
    final leap = _leap.value;
    final center = Offset.lerp(holeCenter, spot.center, leap)! -
        Offset(0, 0.35 * height * 4 * leap * (1 - leap));
    final scale = lerpDouble(0.75, 1, leap)!;
    // Squashes a little as it lands
    final squash = 0.1 * math.sin(math.pi * _bounce.value);
    final transform = Matrix4.identity()
      ..rotateZ(-0.3 * math.sin(math.pi * leap))
      ..scaleByDouble(scale * (1 + 0.6 * squash), scale * (1 - squash), 1, 1);

    return Stack(
      children: [
        Positioned.fromRect(
          rect: spot,
          child: Center(
            child: _halo(ratSize, opacity: math.sin(math.pi * _haloIn.value)),
          ),
        ),
        Positioned.fromRect(
          rect: box,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The rat peeking out, like the day before. Kept under the
              // open box fading in (same box): not washed out
              if (out < 1)
                Transform.rotate(
                  angle: angle,
                  alignment: Alignment.bottomCenter,
                  child: Image.asset(
                      VeganuaryRat.box(VeganuaryRat.boxStages - 1),
                      fit: BoxFit.fill),
                ),
              Opacity(
                opacity: out,
                child: Image.asset(VeganuaryRat.openBox, fit: BoxFit.fill),
              ),
            ],
          ),
        ),
        if (out > 0)
          Positioned.fromRect(
            rect: Rect.fromCenter(
                center: center, width: ratSize.width, height: ratSize.height),
            child: Opacity(
              opacity: out,
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: transform,
                child: Image.asset(VeganuaryRat.animatedRat, fit: BoxFit.fill),
              ),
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
