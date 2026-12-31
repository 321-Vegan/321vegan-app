import 'package:flutter/material.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';
import 'package:vegan_app/widgets/scaner/scan_result_card.dart';

class PendingProductInfoCard extends StatelessWidget {
  final ScanResult productInfo;
  final VoidCallback? onDetails;

  const PendingProductInfoCard({
    super.key,
    required this.productInfo,
    this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    return ScanResultCard(
      name: productInfo.name,
      brand: productInfo.brand,
      accentColor: kAccentYellow,
      statusIcon: ScanResultCard.circleIcon(
        Icons.hourglass_top_rounded,
        kAccentYellow,
      ),
      statusLabel: context.l10n.statusUnderReview,
      spokenNotes: ScanResultCard.warningsOf(context.l10n, productInfo),
      onDetails: ProductDetails(productInfo).isEmpty ? null : onDetails,
      hasBrandAnswer: productInfo.brandAnswer != null,
      extraRows: [
        Text(
          context.l10n.statusUnderReviewDetail,
          style: AppTextStyles.bodyRegular13.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }
}

class AlreadyScannedProductInfoCard extends StatelessWidget {
  final ScanResult productInfo;

  const AlreadyScannedProductInfoCard({
    super.key,
    required this.productInfo,
  });

  @override
  Widget build(BuildContext context) {
    return ScanResultCard(
      name: productInfo.name,
      brand: productInfo.brand,
      accentColor: kAccentYellow,
      statusIcon: ScanResultCard.circleIcon(
        Icons.hourglass_top_rounded,
        kAccentYellow,
      ),
      statusLabel: context.l10n.statusAlreadySent,
      spokenNotes: ScanResultCard.warningsOf(context.l10n, productInfo),
      extraRows: [
        Text(
          context.l10n.statusAlreadySentDetail,
          style: AppTextStyles.bodyRegular13.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }
}
