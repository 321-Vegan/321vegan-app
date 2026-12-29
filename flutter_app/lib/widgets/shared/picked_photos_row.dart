import 'dart:io' show File;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import 'photo_source_sheet.dart';
import 'photo_tile.dart';

/// Thumbnails of the photos picked for an upload, each with a remove
/// button, followed by an "add" tile while fewer than [max] are picked.
///
/// With [onFeaturedChanged], tapping a photo makes it the [featured] one
/// (outlined, with a star), e.g. the main photo of a place.
class PickedPhotosRow extends StatelessWidget {
  final List<File> photos;
  final ValueChanged<List<File>> onChanged;
  final int max;
  final bool enabled;
  final File? featured;
  final ValueChanged<File>? onFeaturedChanged;

  const PickedPhotosRow({
    super.key,
    required this.photos,
    required this.onChanged,
    required this.max,
    this.enabled = true,
    this.featured,
    this.onFeaturedChanged,
  });

  Future<void> _add(BuildContext context) async {
    final picked = await pickPhotos(context, max: max - photos.length);
    if (picked.isNotEmpty) onChanged([...photos, ...picked]);
  }

  @override
  Widget build(BuildContext context) {
    final size = 220.w;
    return Wrap(
      spacing: 24.w,
      runSpacing: 24.w,
      children: [
        for (final (index, photo) in photos.indexed)
          PhotoTile(
            image: FileImage(photo),
            size: size,
            featured: photo == featured,
            semanticLabel: context.l10n.photoNumber(index + 1),
            onTap: enabled && onFeaturedChanged != null
                ? () => onFeaturedChanged!(photo)
                : null,
            overlays: [
              if (enabled)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Semantics(
                    container: true,
                    button: true,
                    label: context.l10n.photoRemoveNumber(index + 1),
                    child: GestureDetector(
                      onTap: () => onChanged([...photos]..remove(photo)),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: kSemanticError,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (photos.length < max)
          Semantics(
            container: true,
            button: true,
            enabled: enabled,
            label: context.l10n.photoAdd,
            child: GestureDetector(
              onTap: enabled ? () => _add(context) : null,
              child: Container(
                width: size,
                height: size,
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: squircleBorder(
                    radius: 30.r,
                    side: const BorderSide(color: kBorderDefault),
                  ),
                ),
                child: Icon(Icons.add_a_photo_outlined,
                    size: 72.sp, color: Colors.grey[500]),
              ),
            ),
          ),
      ],
    );
  }
}
