import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../l10n/l10n.dart';
import '../../services/language_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';
import '../shared/bottom_sheet_shell.dart';
import '../shared/square_icon_button.dart';
import '../shared/tap_area.dart';

/// Each language in its own language, to be found by someone who
/// doesn't read the current one.
String _name(BuildContext context, AppLanguage language) => switch (language) {
      AppLanguage.system => context.l10n.languageSystem,
      AppLanguage.french => 'Français',
      AppLanguage.english => 'English',
      AppLanguage.italian => 'Italiano',
    };

String _flag(AppLanguage language) => switch (language) {
      AppLanguage.system => '',
      AppLanguage.french => '🇫🇷',
      AppLanguage.english => '🇬🇧',
      AppLanguage.italian => '🇮🇹',
    };

/// The flag of the app's language, at the top of the settings: opens the
/// choice of the language.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    // Also rebuilds the button when the language changes
    final label = context.l10n.languageLabel;
    final current = AppLanguage.values
        .firstWhere((language) => language.locale == LanguageService.current);
    return SquareIconButton(
      label: '$label${context.l10n.commonDetail(_name(context, current))}',
      size: 144.w,
      radius: 42.r,
      backgroundColor: Colors.white,
      shadows: const [],
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const _LanguageSheet(),
      ),
      child: _Flag(_flag(current)),
    );
  }
}

/// Drawn by the phone (emoji); not read by screen readers, the language's
/// name being next to it.
class _Flag extends StatelessWidget {
  final String flag;

  const _Flag(this.flag);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Text(flag, style: TextStyle(fontSize: 72.sp, height: 1)),
      );
}

class _LanguageSheet extends StatelessWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return BottomSheetShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Semantics(
              container: true,
              header: true,
              child: Text(context.l10n.languageLabel,
                  style: AppTextStyles.baloo22),
            ),
          ),
          SizedBox(height: 24.h),
          for (final language in LanguageService.choices)
            TapArea.ink(
              selected: language == LanguageService.choice,
              customBorder: squircleBorder(radius: 30.r),
              onTap: () {
                Navigator.of(context).pop();
                LanguageService.choose(language);
              },
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 36.h),
                child: Row(
                  children: [
                    SizedBox(
                      width: 100.w,
                      child: Center(
                        child: language == AppLanguage.system
                            ? Icon(Icons.smartphone_rounded,
                                color: Colors.grey[600], size: 72.sp)
                            : _Flag(_flag(language)),
                      ),
                    ),
                    SizedBox(width: 30.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_name(context, language),
                              style: AppTextStyles.bodyBold15),
                          if (language == AppLanguage.system)
                            Text(
                              context.l10n.languageSystemDetail,
                              style: AppTextStyles.bodyRegular13
                                  .copyWith(color: Colors.grey[600]),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      language == LanguageService.choice
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: language == LanguageService.choice
                          ? primary
                          : kBorderDefault,
                      size: 66.sp,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
