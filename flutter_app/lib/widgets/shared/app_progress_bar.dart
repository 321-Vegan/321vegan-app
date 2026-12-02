import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';

/// Squircle progress bar, yellow by default: pages of a Veganuary day, days
/// of a week, products collected in a Vegandex category.
class AppProgressBar extends StatelessWidget {
  /// 0 to 1.
  final double value;
  final Color color;
  final Color trackColor;

  const AppProgressBar({
    super.key,
    required this.value,
    this.color = kAccentYellow,
    this.trackColor = const Color(0xCCFFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    return ClipSmoothRect(
      radius: squircleRadius(12.h),
      child: SizedBox(
        height: 24.h,
        child: Stack(
          children: [
            Container(color: trackColor),
            AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ClipSmoothRect(
                radius: squircleRadius(12.h),
                child: Container(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
