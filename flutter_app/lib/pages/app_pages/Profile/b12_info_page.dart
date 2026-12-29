import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../../themes/app_spacing.dart';
import '../../../themes/app_text_styles.dart';
import '../../../widgets/shared/app_background.dart';
import '../../../widgets/shared/info_box.dart';

/// Full-screen "Plus d'informations" page explaining B12 supplementation —
/// content validated by Astrid Prévost (dietician), reached from the "Plus
/// d'informations" row in Paramètres › B12 (and from the B12 reminder
/// settings page).
class B12InfoPage extends StatelessWidget {
  const B12InfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(context.l10n.settingsB12Info, style: AppTextStyles.baloo22),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Colors.black87,
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal, 8.h, AppSpacing.pageHorizontal, 32.h),
            children: [
              InfoBox(
                iconAsset: 'lib/assets/images/icons/solid-check.webp',
                text: context.l10n.b12InfoAuthor,
              ),
              SizedBox(height: AppSpacing.item),
              InfoBox(
                iconAsset: 'lib/assets/images/icons/alert-circle.webp',
                text: context.l10n.b12InfoNotice,
              ),
              SizedBox(height: AppSpacing.section),
              _buildSection(
                context.l10n.b12InfoWhy,
                context.l10n.b12InfoWhyText,
              ),
              SizedBox(height: AppSpacing.section),
              _buildDosageSection(),
              SizedBox(height: AppSpacing.section),
              _buildSection(
                context.l10n.b12InfoHow,
                context.l10n.b12InfoHowText,
              ),
              SizedBox(height: AppSpacing.section),
              _buildSection(
                context.l10n.b12InfoWhere,
                context.l10n.b12InfoWhereText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(title, style: AppTextStyles.baloo22),
        ),
        SizedBox(height: AppSpacing.afterTitle),
        Text(
          body,
          style: AppTextStyles.bodyRegular15.copyWith(
            color: Colors.grey[700],
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildDosageSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(l10n.b12InfoDoses, style: AppTextStyles.baloo22),
        ),
        SizedBox(height: AppSpacing.afterTitle),
        Text.rich(
          TextSpan(
            style: AppTextStyles.bodyRegular13.copyWith(
              color: Colors.grey[700],
              height: 1.6,
            ),
            children: [
              TextSpan(
                text: l10n.b12InfoDosesText,
              ),
              TextSpan(
                text: l10n.b12InfoChildren,
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 36.sp,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
