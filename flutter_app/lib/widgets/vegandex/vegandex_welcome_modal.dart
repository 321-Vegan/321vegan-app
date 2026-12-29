import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/bottom_sheet_shell.dart';

/// First-launch intro sheet for the Vegandex, shown once from
/// [VegandexModal]. Pops `true` when dismissed via "C'est parti !" so the
/// caller can mark it as seen for good — swiping the sheet away otherwise
/// leaves it eligible to show again next time. There is no separate "don't
/// show again" opt-out.
class VegandexWelcomeModal extends StatelessWidget {
  const VegandexWelcomeModal({super.key});

  @override
  Widget build(BuildContext context) {
    return BottomSheetShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            context.l10n.dexWelcomeTitle,
            style: AppTextStyles.baloo26,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 62.h),
          Image.asset(
            'lib/assets/images/vegandex.webp',
            height: 420.h,
          ),
          SizedBox(height: 32.h),
          Text(
            context.l10n.dexWelcome1,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyRegular15.copyWith(color: Colors.grey[600]),

          ),
          SizedBox(height: 24.h),
          Text(
            context.l10n.dexWelcome2,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyRegular15.copyWith(color: Colors.grey[600]),

          ),
          SizedBox(height: 48.h),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              label: context.l10n.registerButton,
              backgroundColor: Theme.of(context).colorScheme.primary,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
    );
  }
}
