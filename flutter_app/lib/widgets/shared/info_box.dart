import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';

/// Pale-yellow disclaimer/warning box used across the app (EAN-8 /
/// old-recipe warnings, stat detail sheets). Figma: bg Secondary/Tag,
/// radius 16, padding 15, gap 10, 1px Secondary/Default border — ×3 for
/// ScreenUtil units.
class InfoBox extends StatelessWidget {
  final String text;

  /// Single glyph shown in the circle badge (e.g. 'i', '!'). Ignored when
  /// [iconAsset] is set.
  final String symbol;

  /// Path to an icon asset shown instead of [symbol] — these assets already
  /// bake in their own badge shape, so unlike [symbol] there's no extra
  /// wrapping circle.
  final String? iconAsset;

  /// A plain Material icon shown instead of [symbol]/[iconAsset] (e.g. the
  /// credits box's heart) — like [iconAsset], rendered bare with no
  /// wrapping circle.
  final IconData? icon;

  /// Text, icon and border color; yellow by default (e.g. [kSemanticError]
  /// for something to watch out for).
  final Color color;
  final Color backgroundColor;

  const InfoBox({
    required this.text,
    this.symbol = 'i',
    this.iconAsset,
    this.icon,
    this.color = kAccentYellow,
    this.backgroundColor = kSecondaryTag,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(45.w),
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: squircleBorder(
          radius: 48.r,
          side: BorderSide(color: color),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 42.sp,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ),
          SizedBox(width: 30.w),
          if (icon != null)
            Icon(icon, color: color, size: 56.sp)
          else if (iconAsset != null)
            Image.asset(
              iconAsset!,
              width: 56.w,
              height: 56.w,
              color: color,
              colorBlendMode: BlendMode.srcIn,
            )
          else
            Container(
              width: 56.w,
              height: 56.w,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  symbol,
                  semanticsLabel: '', // Decorative
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 34.sp,
                    fontWeight: FontWeight.bold,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
