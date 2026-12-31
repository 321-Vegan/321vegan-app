import 'package:cached_network_image/cached_network_image.dart';
import 'package:figma_squircle/figma_squircle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/themes/app_shapes.dart';
import 'package:vegan_app/widgets/shared/photo_viewer_page.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

const _objectsBaseUrl = 'https://321vegan-objects.s3.sbg.io.cloud.ovh.net/';

/// The photo of a brand's reply about a product, full screen on tap.
class BrandAnswerPhoto extends StatelessWidget {
  final String brandAnswer;

  const BrandAnswerPhoto({super.key, required this.brandAnswer});

  @override
  Widget build(BuildContext context) {
    final url = '$_objectsBaseUrl$brandAnswer';
    return TapArea(
      onTap: () => PhotoViewerPage.openUrl(context, url),
      label: context.l10n.brandAnswerPhoto,
      child: ClipSmoothRect(
        radius: squircleRadius(24.r),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            CachedNetworkImage(
              imageUrl: url,
              width: double.infinity,
              fit: BoxFit.contain,
              placeholder: (_, __) => Padding(
                padding: EdgeInsets.all(64.w),
                child: const Center(
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              errorWidget: (_, __, ___) => Padding(
                padding: EdgeInsets.all(64.w),
                child: Icon(Icons.image_not_supported,
                    color: Colors.grey[400], size: 60),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(24.w),
              child: Container(
                padding: EdgeInsets.all(12.w),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.zoom_in, color: Colors.white, size: 56.w),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
