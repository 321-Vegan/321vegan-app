import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:figma_squircle/figma_squircle.dart';
import '../../models/product_of_interest.dart';
import '../../services/api_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_button.dart';
import '../shared/app_card.dart';
import 'package:vegan_app/l10n/l10n.dart';

class ShopConfirmationModal extends StatefulWidget {
  final String shopName;
  final int scanEventId;
  final ProductOfInterest product;
  final List<Map<String, dynamic>> nearbyShops;
  /// The OSM ID of the primary proposed shop, if it hasn't been linked yet.
  /// When present, tapping "Yes" will call confirmShop to create and link it.
  final String? shopOsmId;

  const ShopConfirmationModal({
    super.key,
    required this.shopName,
    required this.scanEventId,
    required this.product,
    this.nearbyShops = const [],
    this.shopOsmId,
  });

  @override
  State<ShopConfirmationModal> createState() => _ShopConfirmationModalState();
}

class _ShopConfirmationModalState extends State<ShopConfirmationModal>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  bool _showAlternatives = false;

  final baseUrl = dotenv.env['API_BASE_URL'];

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Pops immediately and thanks via a snackbar on the underlying page;
  // messenger is captured before popping since this widget's context won't survive it.
  void _showThanksAndClose() {
    final messenger = ScaffoldMessenger.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: primary,
          duration: const Duration(seconds: 2),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12.w),
              Text(
                context.l10n.shopThanks,
                style: AppTextStyles.bodyBold15.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _handleNo() async {
    if (widget.nearbyShops.isNotEmpty) {
      setState(() {
        _showAlternatives = true;
      });
    } else {
      await ApiService.updateScanEvent(scanEventId: widget.scanEventId);
      _showThanksAndClose();
    }
  }

  Future<void> _handleYes() async {
    // OSM-only shop: confirm it now so it's created and linked in DB.
    if (widget.shopOsmId != null) {
      await ApiService.confirmShop(
        scanEventId: widget.scanEventId,
        osmId: widget.shopOsmId!,
      );
    }
    _showThanksAndClose();
  }

  Future<void> _handleSelectShop(Map<String, dynamic> shop) async {
    // OSM-only shops carry an osm_id (confirm-shop creates and links them);
    // shops already in DB carry an id (and may have no osm_id).
    final osmId = shop['osm_id'] as String?;
    final shopId = shop['id'] as int?;

    if (osmId != null) {
      await ApiService.confirmShop(
        scanEventId: widget.scanEventId,
        osmId: osmId,
      );
    } else if (shopId != null) {
      await ApiService.updateScanEvent(
        scanEventId: widget.scanEventId,
        shopId: shopId,
      );
    } else {
      await ApiService.updateScanEvent(scanEventId: widget.scanEventId);
    }
    _showThanksAndClose();
  }

  Future<void> _handleNoneOfThese() async {
    await ApiService.updateScanEvent(scanEventId: widget.scanEventId);
    _showThanksAndClose();
  }

  @override
  Widget build(BuildContext context) {
    final decodedShopName = widget.shopName;
    final primary = Theme.of(context).colorScheme.primary;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          FadeTransition(
            opacity: _fadeAnimation,
            child: Container(
              color: Colors.black.withValues(alpha: 0.7),
            ),
          ),

          Center(
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 40.w),
                child: AppCard(
                  padding: EdgeInsets.all(32.w),
                  child: _showAlternatives
                      ? _buildAlternativesContent(primary)
                      : _buildConfirmationContent(decodedShopName, primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationContent(String decodedShopName, Color primary) {
    // What is before and after the shop's name, in bold
    const mark = '\u0001';
    final question = context.l10n.shopQuestion(mark).split(mark);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipSmoothRect(
              radius: squircleRadius(24.r),
              child: SizedBox(
                width: 200.w,
                height: 200.w,
                child: CachedNetworkImage(
                  imageUrl: '$baseUrl/${widget.product.image}',
                  fit: BoxFit.contain,
                  placeholder: (context, url) => Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: primary,
                    ),
                  ),
                  errorWidget: (context, url, error) => Center(
                    child: Text(
                      widget.product.name.isNotEmpty
                          ? widget.product.name[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 64.sp,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -1,
                        color: primary.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(width: 24.w),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.shopTitle,
                    style: AppTextStyles.baloo22.copyWith(color: kSemanticSuccess),
                  ),

                  SizedBox(height: 16.h),

                  Text(
                      widget.product.name,
                      style: AppTextStyles.baloo22,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                  SizedBox(height: 16.h),

                  RichText(
                    text: TextSpan(
                      style: AppTextStyles.bodyRegular15.copyWith(
                        color: Colors.grey[700],
                        height: 1.4,
                      ),
                      children: [
                        TextSpan(text: question.first),
                        TextSpan(
                          text: decodedShopName,
                          style:
                              AppTextStyles.bodyBold15.copyWith(color: kSemanticSuccess),
                        ),
                        TextSpan(text: question.last),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        SizedBox(height: 32.h),

        Row(
          children: [
            Expanded(
              child: AppButton(
                label: context.l10n.commonNo,
                backgroundColor: Colors.white,
                foregroundColor: Colors.grey[700]!,
                borderColor: kBorderDefault,
                onPressed: _handleNo,
              ),
            ),

            SizedBox(width: 16.w),

            Expanded(
              child: AppButton(
                label: context.l10n.commonYes,
                backgroundColor: primary,
                onPressed: _handleYes,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAlternativesContent(Color primary) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipSmoothRect(
              radius: squircleRadius(24.r),
              child: SizedBox(
                width: 200.w,
                height: 200.w,
                child: CachedNetworkImage(
                  imageUrl: '$baseUrl/${widget.product.image}',
                  fit: BoxFit.contain,
                  placeholder: (context, url) => Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: primary,
                    ),
                  ),
                  errorWidget: (context, url, error) => Center(
                    child: Text(
                      widget.product.name.isNotEmpty
                          ? widget.product.name[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 64.sp,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -1,
                        color: primary.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(width: 24.w),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.shopOthersTitle,
                    style: AppTextStyles.baloo22,
                  ),

                  SizedBox(height: 8.h),

                  Text(
                    context.l10n.shopOthersQuestion,
                    style: AppTextStyles.bodyRegular13
                        .copyWith(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ],
        ),

        SizedBox(height: 24.h),

        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 600.h),
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: widget.nearbyShops.length,
            separatorBuilder: (_, __) => SizedBox(height: 8.h),
            itemBuilder: (context, index) {
              final shop = widget.nearbyShops[index];
              final name = shop['name'] as String? ??
                  context.l10n.shopUnknown;
              final address = shop['address'] as String?;
              final city = shop['city'] as String?;
              final subtitle = [address, city]
                  .where((s) => s != null && s.isNotEmpty)
                  .join(', ');

              return SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _handleSelectShop(shop),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 20.h,
                    ),
                    shape: squircleBorder(radius: 42.r),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              style: AppTextStyles.bodyBold15
                                  .copyWith(color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                            if (subtitle.isNotEmpty)
                              Text(
                                subtitle,
                                style: AppTextStyles.bodyRegular13.copyWith(
                                  color: Colors.white.withValues(alpha: 0.7),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        SizedBox(height: 20.h),

        SizedBox(
          width: double.infinity,
          child: AppButton(
            label: context.l10n.shopNone,
            backgroundColor: Colors.white,
            foregroundColor: Colors.grey[700]!,
            borderColor: kBorderDefault,
            onPressed: _handleNoneOfThese,
          ),
        ),
      ],
    );
  }
}
