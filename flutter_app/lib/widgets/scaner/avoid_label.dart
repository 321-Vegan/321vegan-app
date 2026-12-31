import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';

/// "À éviter", next to the name of a brand.
class AvoidLabel extends StatelessWidget {
  const AvoidLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.thumb_down, size: 39.sp, color: kSemanticError),
        SizedBox(width: 9.w),
        Text(
          context.l10n.resultAvoid,
          style: AppTextStyles.bodyMedium15.copyWith(color: kSemanticError),
        ),
      ],
    );
  }
}
