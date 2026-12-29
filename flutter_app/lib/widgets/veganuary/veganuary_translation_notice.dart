import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../l10n/l10n.dart';
import '../../services/veganuary_launch.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_background.dart';
import '../shared/app_button.dart';

/// The course's tab when the app is in English: its content is only in
/// French ([VeganuaryLaunch.awaitsTranslation]), with a button to follow it
/// that way.
class VeganuaryTranslationNotice extends StatelessWidget {
  const VeganuaryTranslationNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal, vertical: 60.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'lib/assets/images/characters/cow-ok.webp',
                  height: 420.h,
                  excludeFromSemantics: true,
                ),
                SizedBox(height: 48.h),
                Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    context.l10n.courseUnavailableTitle,
                    style: AppTextStyles.baloo26,
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(height: AppSpacing.afterTitle),
                Text(
                  context.l10n.courseUnavailableMessage,
                  style: AppTextStyles.bodyRegular15
                      .copyWith(color: Colors.grey[700], height: 1.4),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: AppSpacing.section),
                AppButton(
                  label: context.l10n.courseContinueInFrench,
                  backgroundColor: kAccentYellow,
                  onPressed: VeganuaryLaunch.continueInFrench,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
