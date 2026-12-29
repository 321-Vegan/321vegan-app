import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/helpers/problem_labels.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/pages/app_pages/Scan/product_info_helper.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/services/notification_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_shapes.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/app_background.dart';

/// Full-screen page listing every product the user has submitted.
/// Pushed from the Scan page and from Settings ("Envoyés" row).
class SentProductsPage extends StatefulWidget {
  const SentProductsPage({super.key});

  @override
  State<SentProductsPage> createState() => _SentProductsPageState();
}

class _SentProductsPageState extends State<SentProductsPage> {
  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;
  int _totalSubmissions = 0;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    final codes = await PreferencesHelper.getSuccessfulCodesFromPreferences();
    final total = await PreferencesHelper.getTotalSuccessfulSubmissions();
    await _searchSentCodesInDb(codes.reversed.toList());
    if (mounted) {
      setState(() {
        _totalSubmissions = total;
        _isLoading = false;
      });
    }
  }

  Future<void> _searchSentCodesInDb(List<String> codes) async {
    final Map<String, Map<String, dynamic>> processedCodes = {};

    for (final code in codes) {
      final productInfo = await ProductInfoHelper.getProductInfo(code);

      // Not reviewed yet (not in the local DB): show what the user typed
      // when submitting it instead of a generic "Produit inconnu".
      final isNotYetProcessed = productInfo.status == ScanStatus.alreadyScanned ||
          productInfo.status == ScanStatus.unknown;
      final submitted =
          isNotYetProcessed ? await PreferencesHelper.getSubmittedProductInfo(code) : null;

      final name = submitted?['name']?.isNotEmpty == true
          ? submitted!['name']!
          : productInfo.name;
      final brand = submitted?['brand']?.isNotEmpty == true
          ? submitted!['brand']!
          : productInfo.brand;

      processedCodes[code] = {
        'code': productInfo.code,
        'name': name,
        'brand': brand,
        'status': productInfo.status,
        'problem': productInfo.problem,
      };
    }

    if (mounted) {
      setState(() => _products = processedCodes.values.toList());
    }
  }

  /// "Not yet in the database" (alreadyScanned/unknown) means the submission
  /// is still being processed server-side, distinct from "in the database,
  /// awaiting moderation" (pending).
  ({IconData icon, Color color, String label}) _statusInfo(
      ScanStatus status, String? problem) {
    switch (status) {
      case ScanStatus.vegan:
        return (icon: Icons.check_circle, color: kSemanticSuccess, label: context.l10n.statusVegan);
      case ScanStatus.notVegan:
        final reason = (problem != null && problem.isNotEmpty)
            ? context.l10n.commonDetail(
                problemLabel(problem, english: LanguageService.isEnglish))
            : '';
        return (
          icon: Icons.cancel,
          color: kSemanticError,
          label: '${context.l10n.statusNotVegan}$reason'
        );
      case ScanStatus.pending:
        return (
          icon: Icons.schedule,
          color: kAccentYellow,
          label: context.l10n.historyPending
        );
      case ScanStatus.notFound:
        return (icon: Icons.help_outline, color: Colors.grey, label: context.l10n.historyNotFound);
      case ScanStatus.alreadyScanned:
      case ScanStatus.unknown:
        return (
          icon: Icons.hourglass_top,
          color: Colors.grey,
          label: context.l10n.sentProcessing
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            context.l10n.sentTitle,
            style: AppTextStyles.baloo22,
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: kTextPrimary,
        ),
        body: SafeArea(
          top: false,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _products.isEmpty
                  ? _buildEmptyState()
                  : _buildList(),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 60.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'lib/assets/images/characters/cow-mby.webp',
              width: 220.w,
              height: 220.w,
            ),
            SizedBox(height: 36.h),
            Text(
              context.l10n.sentEmptyTitle,
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 52.sp,
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
                color: kTextPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),
            Text(
              context.l10n.sentEmptyMessage,
              style: TextStyle(fontSize: 40.sp, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 48.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  NotificationService.navigateToScan.value = true;
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAccentYellow,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 20.h),
                  elevation: 0,
                  shape: squircleBorder(radius: 42.r),
                ),
                child: Text(
                  context.l10n.historyScanButton,
                  style: TextStyle(fontSize: 42.sp, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(48.w, 12.h, 48.w, 32.h),
      itemCount: _products.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: Text(
              context.l10n.sentTotal(_totalSubmissions),
              style: TextStyle(
                fontSize: 38.sp,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.only(bottom: 20.h),
          child: _buildProductCard(_products[index - 1]),
        );
      },
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final code = product['code'] as String;
    final name = product['name'] as String;
    final brand = product['brand'] as String;
    final status = _statusInfo(
      product['status'] as ScanStatus,
      product['problem'] as String?,
    );

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 60.w, vertical: 45.h),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: squircleBorder(
          radius: 36.r,
          side: const BorderSide(color: kBorderDefault),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name.isNotEmpty ? name : context.l10n.commonUnknownProduct,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.baloo17,
          ),
          SizedBox(height: 4.h),
          Text(
            brand.isNotEmpty ? brand : context.l10n.commonUnknownBrand,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyMedium15.copyWith(color: Colors.grey[500]),
          ),
          SizedBox(height: 4.h),
          Text(
            code,
            style: TextStyle(fontSize: 34.sp, color: Colors.grey[400]),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Icon(status.icon, size: 40.sp, color: status.color),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  status.label,
                  style: AppTextStyles.bodyMedium15.copyWith(color: status.color),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
