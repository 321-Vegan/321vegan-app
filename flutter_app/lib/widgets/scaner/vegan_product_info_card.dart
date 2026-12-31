import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/services/subscription_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';
import 'package:vegan_app/widgets/scaner/product_rating_pill.dart';
import 'package:vegan_app/widgets/scaner/product_scores_section.dart';
import 'package:vegan_app/widgets/scaner/scan_result_card.dart';
import 'package:vegan_app/widgets/shared/tag_chip.dart';

class VeganProductInfoCard extends StatelessWidget {
  final ScanResult productInfo;
  final bool showBoycott;
  final bool showScores;
  final VoidCallback? onDetails;

  /// Product rating, provided by the scan page (null while unknown).
  final double? ratingAverage;
  final int? ratingCount;

  const VeganProductInfoCard({
    super.key,
    required this.productInfo,
    this.showBoycott = true,
    this.showScores = true,
    this.onDetails,
    this.ratingAverage,
    this.ratingCount,
  });

  @override
  Widget build(BuildContext context) {
    final avoid =
        ProductDetails(productInfo, showBoycott: showBoycott).avoid != null;
    final Color accentColor =
        productInfo.biodynamic ? kAccentYellow : kSemanticSuccess;

    return ScanResultCard(
      name: Helper.truncate(productInfo.name, 45),
      brand: (() {
        final brand = productInfo.brand;
        if (brand.isEmpty) return '';
        var formatted = '${brand[0].toUpperCase()}${brand.substring(1)}';
        if (formatted.length > 30) formatted = '${formatted.substring(0, 30)}...';
        return formatted;
      })(),
      accentColor: accentColor,
      statusIcon: Image.asset(
        'lib/assets/images/icons/solid-check.webp',
        width: 64.w,
        height: 64.w,
        color: accentColor,
        colorBlendMode: BlendMode.srcIn,
      ),
      statusLabel: productInfo.biodynamic
          ? context.l10n.statusPlantBased
          : context.l10n.statusVegan,
      avoid: avoid,
      onDetails: onDetails,
      hasBrandAnswer: productInfo.brandAnswer != null,
      // Same conditions as the tags of the card
      spokenNotes: [
        if (avoid) context.l10n.resultAvoidBrand,
        if (productInfo.biodynamic) context.l10n.resultBiodynamicSpoken,
        ...ScanResultCard.warningsOf(context.l10n, productInfo),
      ],
      // Cosmetics and household products have no Nutri-Score or Green-Score.
      scores: productInfo.hasScores
          ? ProductScoresSection(
              barcode: productInfo.code,
              isSubscribed: SubscriptionService.isSubscribed,
              enabled: showScores,
              onTap: onDetails,
            )
          : null,
      extraRows: [
        // Biodynamic products aren't considered vegan: not rated.
        if (productInfo.biodynamic)
          TagChip(
            label: context.l10n.resultBiodynamic,
            icon: Icons.thumb_down,
            color: kSemanticError,
          )
        else
          ProductRatingPill(
            average: ratingAverage,
            count: ratingCount,
          ),
      ],
    );
  }
}
