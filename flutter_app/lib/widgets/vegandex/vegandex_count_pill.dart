import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_text_styles.dart';

/// "3/12" pill next to a Vegandex category's name: products collected out of
/// all its products, green once they all are.
class VegandexCountPill extends StatelessWidget {
  final int collected;
  final int total;

  const VegandexCountPill({
    super.key,
    required this.collected,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final complete = total > 0 && collected >= total;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
      decoration: ShapeDecoration(
        color:
            complete ? kSemanticSuccess.withValues(alpha: 0.1) : kSecondaryTag,
        shape: const StadiumBorder(),
      ),
      child: Text(
        '$collected/$total',
        style: AppTextStyles.bodyBold11
            .copyWith(color: complete ? kSemanticSuccess : kAccentYellow),
      ),
    );
  }
}
