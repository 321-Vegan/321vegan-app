import 'package:flutter/material.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/scaner/scan_result_card.dart';
import 'package:vegan_app/widgets/shared/app_button.dart';

/// Inline result card for a product missing from the database
/// ([ScanStatus.unknown]) or submitted but still unidentified
/// ([ScanStatus.notFound]). Shown inline instead of auto-popping
/// [UnknownProductModal], so a misread doesn't block the scanner.
class UnknownProductInfoCard extends StatelessWidget {
  final ScanResult productInfo;
  final VoidCallback onSendInfo;

  const UnknownProductInfoCard({
    super.key,
    required this.productInfo,
    required this.onSendInfo,
  });

  bool get _alreadySubmitted => productInfo.status == ScanStatus.notFound;

  @override
  Widget build(BuildContext context) {
    return ScanResultCard(
      name: productInfo.name,
      brand: productInfo.brand,
      accentColor: kAccentYellow,
      statusIcon: ScanResultCard.circleIcon(
        Icons.send,
        kAccentYellow,
      ),
      statusLabel: _alreadySubmitted
          ? context.l10n.statusMissingInfo
          : context.l10n.statusNotListed,
      spokenNotes: ScanResultCard.warningsOf(context.l10n, productInfo),
      extraRows: [
        Text(
          _alreadySubmitted
              ? context.l10n.statusMissingInfoDetail
              : context.l10n.statusNotListedDetail,
          style: AppTextStyles.bodyRegular13.copyWith(color: Colors.grey[600]),
        ),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            label: _alreadySubmitted
                ? context.l10n.statusMissingInfoButton
                : context.l10n.statusNotListedButton,
            backgroundColor: kAccentYellow,
            onPressed: onSendInfo,
          ),
        ),
      ],
    );
  }
}
