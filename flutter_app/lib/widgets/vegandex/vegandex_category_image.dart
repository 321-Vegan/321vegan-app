import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/product_category.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';

/// A Vegandex category's picture on the theme color, filling the space it is
/// given: its image from the API, or its initial when it has none or the
/// image can't be loaded.
class VegandexCategoryImage extends StatelessWidget {
  final ProductCategory category;

  const VegandexCategoryImage({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final name = category.name.trim();
    final initial = Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          name.isEmpty ? '' : name.characters.first.toUpperCase(),
          style: AppTextStyles.baloo90.copyWith(color: Colors.white),
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(28.w),
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.primary,
        shape: squircleBorder(radius: 36.r),
      ),
      child: category.image.isEmpty
          ? initial
          : CachedNetworkImage(
              imageUrl: '${dotenv.env['API_BASE_URL']}/${category.image}',
              fit: BoxFit.contain,
              placeholder: (_, __) => const SizedBox.shrink(),
              errorWidget: (_, __, ___) => initial,
            ),
    );
  }
}
