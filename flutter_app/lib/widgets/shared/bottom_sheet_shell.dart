import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../themes/app_shapes.dart';

/// Common shell for `showModalBottomSheet` content: white squircle card with
/// rounded top corners, a grey drag handle, and safe-area-aware padding.
/// Pass `isScrollControlled: true` and `backgroundColor: Colors.transparent`
/// to `showModalBottomSheet` when using this as the builder's root.
class BottomSheetShell extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color backgroundColor;
  final EdgeInsetsGeometry? padding;

  /// Painted over [backgroundColor], behind the content, clipped to the
  /// sheet's shape and sized to it (e.g. a seasonal gradient with
  /// particles, see `SeasonalThemeSheet`).
  final Widget? background;

  /// False when a decoration laid over the top edge covers the drag handle
  /// (winter ice): it keeps its room, so the content doesn't move.
  final bool showHandle;

  const BottomSheetShell({
    super.key,
    required this.child,
    this.radius = 24,
    this.backgroundColor = Colors.white,
    this.padding,
    this.background,
    this.showHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ??
          EdgeInsets.only(
            left: 24.w,
            right: 24.w,
            top: 12.h,
            bottom: MediaQuery.of(context).padding.bottom + 24.h,
          ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 70.w,
              height: 8.h,
              decoration: showHandle
                  ? BoxDecoration(
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(3.r),
                    )
                  : null,
            ),
          ),
          SizedBox(height: 64.h),
          child,
        ],
      ),
    );
    return Container(
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: squircleBorderOnly(topLeft: radius, topRight: radius),
      ),
      clipBehavior: background == null ? Clip.none : Clip.antiAlias,
      child: background == null
          ? content
          : Stack(
              children: [
                Positioned.fill(child: background!),
                content,
              ],
            ),
    );
  }
}
