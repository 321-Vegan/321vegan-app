import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/helper.dart';
import 'package:vegan_app/helpers/problem_labels.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';
import 'package:vegan_app/widgets/scaner/scan_result_card.dart';

class RejectedProductInfoCard extends StatelessWidget {
  final ScanResult productInfo;
  final VoidCallback? onDetails;

  const RejectedProductInfoCard({
    super.key,
    required this.productInfo,
    this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final reason = productInfo.problem;
    final brand = productInfo.brand;

    return ScanResultCard(
      name: Helper.truncate(productInfo.name, 45),
      brand: (() {
        if (brand.isEmpty) return '';
        var formatted = '${brand[0].toUpperCase()}${brand.substring(1)}';
        if (formatted.length > 30) formatted = '${formatted.substring(0, 30)}...';
        return formatted;
      })(),
      accentColor: kSemanticError,
      statusIcon: Image.asset(
        'lib/assets/images/icons/solid-close.webp',
        width: 64.w,
        height: 64.w,
        color: kSemanticError,
        colorBlendMode: BlendMode.srcIn,
      ),
      statusLabel: context.l10n.statusNotVegan,
      statusDetail: reason == null
          ? null
          : problemLabel(reason, english: LanguageService.isEnglish),
      onDetails: ProductDetails(productInfo).isEmpty ? null : onDetails,
      hasBrandAnswer: productInfo.brandAnswer != null,
      spokenNotes: ScanResultCard.warningsOf(context.l10n, productInfo),
    );
  }
}
