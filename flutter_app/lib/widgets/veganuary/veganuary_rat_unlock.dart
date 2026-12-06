import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../helpers/preference_helper.dart';
import '../../models/veganuary/veganuary_rat.dart';
import '../../services/auth_service.dart';
import '../../themes/app_colors.dart';
import 'veganuary_rat_parcel.dart';

/// Makes the course's rat the avatar (on the account too when logged in).
Future<void> useVeganuaryRatAsAvatar() async {
  await PreferencesHelper.saveAvatar(VeganuaryRat.avatar);
  if (AuthService.isLoggedIn) {
    await AuthService.updateUser(avatar: VeganuaryRat.avatar);
  }
}

/// Week [week] just done. The first week, the rat jumps out of the box it
/// was in all week (see [VeganuaryRat.box]) and lands next to it. The next
/// ones, the parcel that came next to it, stamped all week (see
/// [VeganuaryRatParcel]), vanishes, the week's item in its place, which
/// flies onto the rat.
/// Straight to the end if the phone asks for fewer animations.
class VeganuaryRatUnlock extends StatefulWidget {
  final int week;

  /// Its width follows (the rat and the box next to it). Shrinks to fit a
  /// narrow screen.
  final double height;

  /// The stamps the week's parcel got: a day each, but the last.
  final int stamps;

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
    this.stamps = VeganuaryRat.stamps,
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

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _dressed = false;
  bool _started = false;

  late final Animation<double> _swap = _interval(_landAt - 0.02, 0.8);
  late final Animation<double> _bounce = _interval(_landAt, 0.92);
  // The first week: the box shakes, the rat wriggling out, then jumps
  late final Animation<double> _shake = _interval(0, 0.42);
  late final Animation<double> _out = _interval(0.42, 0.47);
  late final Animation<double> _leap = _interval(0.45, _landAt);
  late final Animation<double> _haloIn = _interval(_landAt - 0.05, 1);
  // The next weeks: the parcel shakes and vanishes in a puff, the item
  // in its place; it floats, flies onto the rat, which then jumps to the
  // middle (nothing next to it anymore)
  late final Animation<double> _vanish = _interval(0.4, 0.47, Curves.easeIn);
  late final Animation<double> _puff = _interval(0.4, 0.62, Curves.easeOut);
  late final Animation<double> _popOut =
      _interval(0.41, 0.53, Curves.easeOutBack);
  late final Animation<double> _popIn = _interval(0.41, 0.45);
  late final Animation<double> _float = _interval(0.53, 0.6);
  late final Animation<double> _flyOver =
      _interval(0.6, _landAt, Curves.easeInOutCubic);
  late final Animation<double> _settle = _interval(_landAt, 0.82);
  late final Animation<double> _toMiddle = _interval(0.82, 1, Curves.easeInOut);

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
    // Next to the box it came out of, or to the parcel its item comes out
    // of
    final size = Size(
      widget.height *
          (item == null
              ? VeganuaryRatScene.aspectRatio
              : VeganuaryRatScene.parcelAspectRatio),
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
                : _buildOutOfParcel(size, item),
          ),
        ),
      ),
    );
  }

  /// The first week: the box the rat was peeking out of shakes, the rat
  /// jumps out of its hole and lands next to it, a halo behind it.
  Widget _buildOutOfBox(Size size) {
    final height = size.height;
    final box = VeganuaryRatScene.box(size);
    final spot = VeganuaryRatScene.rat(size);
    final ratSize = spot.size;
    final holeCenter = VeganuaryRatScene.hole(box);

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

  /// The next weeks: the rat waits next to its parcel, stamped all week.
  /// The parcel shakes and vanishes in a puff, the item showing up big in
  /// its place. It floats a moment, then flies onto the rat, which jumps
  /// to the middle, a halo behind it.
  Widget _buildOutOfParcel(Size size, VeganuaryRatItem item) {
    final height = size.height;
    final box = VeganuaryRatScene.parcel(size);
    final spot = VeganuaryRatScene.ratByParcel(size);
    // The item's place on the rat, in its spot
    final bounds = Rect.fromLTRB(
      item.bounds.left * spot.width,
      item.bounds.top * spot.height,
      item.bounds.right * spot.width,
      item.bounds.bottom * spot.height,
    );
    final target = spot.topLeft + bounds.center;
    // Shown big where the parcel was: about half the scene's height, wide
    // or high
    final big = 0.5 * height / math.max(bounds.width, bounds.height);

    final shake = _shake.value;
    final angle =
        0.04 * math.sin(math.pi * shake) * math.sin(shake * math.pi * 10);
    final vanish = _vanish.value;

    final out = _popOut.value;
    final fly = _flyOver.value;
    final float = _float.value;
    // Rising a little while it floats, then in an arc onto the rat
    final floating = box.center - Offset(0, 0.08 * height * float);
    final position = Offset.lerp(floating, target, fly)! -
        Offset(0, 0.25 * height * 4 * fly * (1 - fly));
    final scale = lerpDouble(lerpDouble(0.2, big, out)!, 1, fly)!;
    // Wobbles a little while it floats, as if pleased with itself
    final wobble = math.sin(float * math.pi * 2) * 0.1 * (1 - fly);
    final itemTransform = Matrix4.identity()
      ..translateByDouble(position.dx - spot.left, position.dy - spot.top, 0, 1)
      ..rotateZ(wobble)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);

    // A little jump when the item lands on it, then a hop to the middle
    final jump = 1 + 0.06 * math.sin(math.pi * _settle.value);
    final toMiddle = _toMiddle.value;
    final rat = spot.shift(Offset(
      ((size.width - spot.width) / 2 - spot.left) * toMiddle,
      -0.12 * height * math.sin(math.pi * toMiddle),
    ));
    final swap = _swap.value;
    final puff = _puff.value;

    return Stack(
      // The item's arc, at the top
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: rat,
          child: Center(
            child: _halo(spot.size, opacity: math.sin(math.pi * _haloIn.value)),
          ),
        ),
        if (vanish < 1)
          Positioned.fromRect(
            rect: box,
            child: Opacity(
              opacity: 1 - vanish,
              child: Transform.scale(
                scale: 1 + 0.25 * vanish,
                child: Transform.rotate(
                  angle: angle,
                  alignment: Alignment.bottomCenter,
                  child: VeganuaryStampedBox(stamps: widget.stamps),
                ),
              ),
            ),
          ),
        if (puff > 0 && puff < 1)
          Positioned.fill(
            child: CustomPaint(
              painter: _PuffPainter(
                center: box.center,
                radius: 0.55 * box.height,
                progress: puff,
              ),
            ),
          ),
        Positioned.fromRect(
          rect: rat,
          child: Transform.scale(
            scale: jump,
            alignment: Alignment.bottomCenter,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Kept under the new one fading in (same rat, its item on):
                // not washed out
                Opacity(
                  opacity: swap < 1 ? 1 : 0,
                  child: Image.asset(VeganuaryRat.ratBefore(widget.week),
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
        // Over the rat once landed: the new rat, faded in, has it too
        if (out > 0 && swap < 1)
          Positioned.fromRect(
            rect: spot,
            child: Opacity(
              opacity: (_popIn.value * (1 - swap)).clamp(0.0, 1.0),
              child: Transform(
                transform: itemTransform,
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

/// A puff where the parcel was: sparks flying out from [center] and fading,
/// as [progress] goes from 0 to 1.
class _PuffPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final double progress;

  _PuffPainter({
    required this.center,
    required this.radius,
    required this.progress,
  });

  static const int _sparks = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = kAccentYellow.withValues(alpha: 1 - progress)
      ..strokeWidth = 0.05 * radius * (1 - 0.5 * progress)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _sparks; i++) {
      // Every other one shorter, a little apart
      final angle = 2 * math.pi * (i + 0.3 * (i % 2)) / _sparks;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final reach = radius * (i.isEven ? 1 : 0.75);
      final end = lerpDouble(0.3, 1, progress)! * reach;
      final length = 0.22 * reach * (1 - progress);
      canvas.drawLine(
          center + direction * (end - length), center + direction * end, paint);
    }
  }

  @override
  bool shouldRepaint(_PuffPainter old) =>
      old.progress != progress || old.center != center || old.radius != radius;
}
