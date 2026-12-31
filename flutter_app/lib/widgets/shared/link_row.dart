import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

/// A link to a website, on a line tall enough for a finger. To put under each
/// other, without spacing.
class LinkRow extends StatelessWidget {
  final String label;
  final String url;

  /// Before the label: the number of a source.
  final String? prefix;

  /// Read instead of the texts.
  final String? semanticsLabel;

  const LinkRow({
    super.key,
    required this.label,
    required this.url,
    this.prefix,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    return TapArea(
      link: true,
      label: semanticsLabel,
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 30.h),
        child: Row(
          children: [
            if (prefix != null) ...[
              Text(prefix!,
                  style: AppTextStyles.bodyBold13
                      .copyWith(color: Colors.grey[600])),
              SizedBox(width: 18.w),
            ],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium15.copyWith(
                  color: kTextPrimary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            SizedBox(width: 18.w),
            Icon(Icons.open_in_new, size: 48.sp, color: Colors.grey[600]),
          ],
        ),
      ),
    );
  }
}
