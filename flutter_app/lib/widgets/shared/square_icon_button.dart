import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';

/// Square/squircle icon-only button used as a floating action or header
/// control across the app.
///
/// Use [SquareIconButton.action] for the common case (48×48, radius 14) —
/// two close Figma tokens were merged into one spec since the difference
/// wasn't visible enough to justify two presets. For anything else (custom
/// size/shadow/background, or a non-[Icon] child), use the base
/// constructor directly.
class SquareIconButton extends StatelessWidget {
  final VoidCallback? onTap;

  /// Read by screen readers, since the button only shows an icon: what it
  /// does ("Partager"), with its count if it has a badge.
  final String label;

  /// Second action on a long press, with its [longPressHint] for screen
  /// readers ("Ajouter à une sélection").
  final VoidCallback? onLongPress;
  final String? longPressHint;
  final Widget child;
  final double size;
  final double radius;
  final Color backgroundColor;
  final List<BoxShadow> shadows;

  const SquareIconButton({
    required this.label,
    required this.onTap,
    required this.child,
    required this.size,
    required this.radius,
    required this.backgroundColor,
    required this.shadows,
    this.onLongPress,
    this.longPressHint,
    super.key,
  });

  /// "Square action button" spec: 48×48, radius 14, alpha-0.15 shadow.
  /// Pass [shadows] (e.g. `const []`) to override the default shadow.
  factory SquareIconButton.action({
    Key? key,
    required String label,
    VoidCallback? onTap,
    IconData? icon,
    Color iconColor = kTextPrimary,
    double iconSize = 72,
    Color backgroundColor = Colors.white,
    List<BoxShadow>? shadows,
    Widget? child,
  }) {
    assert(icon != null || child != null,
        'SquareIconButton.action needs an icon or a custom child');
    return SquareIconButton(
      key: key,
      label: label,
      onTap: onTap,
      size: 144.w,
      radius: 42.r,
      backgroundColor: backgroundColor,
      shadows: shadows ??
          [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
      child: child ?? Icon(icon, color: iconColor, size: iconSize.sp),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      onLongPressHint: longPressHint,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          width: size,
          height: size,
          decoration: ShapeDecoration(
            color: backgroundColor,
            shape: squircleBorder(radius: radius),
            shadows: shadows,
          ),
          child: ExcludeSemantics(child: Center(child: child)),
        ),
      ),
    );
  }
}
