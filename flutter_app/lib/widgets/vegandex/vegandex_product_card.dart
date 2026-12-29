import 'package:cached_network_image/cached_network_image.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../models/product_of_interest.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';
import '../shared/tap_area.dart';

/// A product of a Vegandex category: in color with a check once collected,
/// greyed out before.
class VegandexProductCard extends StatelessWidget {
  final ProductOfInterest product;
  final bool collected;
  final VoidCallback? onTap;

  const VegandexProductCard({
    super.key,
    required this.product,
    required this.collected,
    this.onTap,
  });

  /// Height of a card [width] wide, for the grid's row height.
  static double heightFor(double width) => width + 180.h;

  @override
  Widget build(BuildContext context) {
    final shape = squircleBorder(
        radius: 24.r, side: const BorderSide(color: kBorderDefault));
    final noImage = Container(
      color: Colors.grey[100],
      child: Icon(
        Icons.image_not_supported,
        size: 48.sp,
        color: Colors.grey[400],
      ),
    );

    return Material(
      color: Colors.white,
      shape: shape,
      child: TapArea.ink(
        isButton: onTap != null,
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipSmoothRect(
                        radius: squircleRadius(16.r),
                        child: ColorFiltered(
                          colorFilter: collected
                              ? const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.multiply,
                                )
                              : const ColorFilter.mode(
                                  Colors.grey,
                                  BlendMode.saturation,
                                ),
                          child: product.image.isEmpty
                              ? noImage
                              : CachedNetworkImage(
                                  imageUrl:
                                      '${dotenv.env['API_BASE_URL']}/${product.image}',
                                  fit: BoxFit.contain,
                                  placeholder: (_, __) => Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => noImage,
                                ),
                        ),
                      ),
                    ),
                    if (collected)
                      Positioned(
                        top: 6.w,
                        right: 6.w,
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: const BoxDecoration(
                            color: kSemanticSuccess,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check,
                              size: 64.sp, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium15.copyWith(height: 1.1),
              ),
              Text(
                product.brandName,
                // The check or the grey picture
                semanticsLabel: collected
                    ? context.l10n.vegandexFoundSpoken(product.brandName)
                    : context.l10n.vegandexNotFoundSpoken(product.brandName),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
