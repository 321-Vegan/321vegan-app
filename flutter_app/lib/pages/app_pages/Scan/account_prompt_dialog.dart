import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/app_button.dart';
import 'package:vegan_app/widgets/shared/bottom_sheet_shell.dart';

/// Nudge shown every 5th scan for a logged-out user to create an account —
/// not permanently dismissible, so it keeps resurfacing after "Plus tard".
class AccountPromptDialog extends StatelessWidget {
  final VoidCallback onCreateAccount;

  const AccountPromptDialog({super.key, required this.onCreateAccount});

  @override
  Widget build(BuildContext context) {
    return BottomSheetShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(
            'lib/assets/images/characters/cow-ok.webp',
            height: 260.h,
          ),
          SizedBox(height: 24.h),
          Text(
            context.l10n.scanAccountTitle,
            style: AppTextStyles.baloo26,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 16.h),
          Text(
            context.l10n.scanAccountMessage,
            style: AppTextStyles.bodyRegular15.copyWith(
              color: Colors.grey[600],
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 32.h),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: context.l10n.commonLater,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.grey[700]!,
                  borderColor: kBorderDefault,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: AppButton(
                  label: context.l10n.scanAccountButton,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  onPressed: () {
                    Navigator.of(context).pop();
                    onCreateAccount();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
