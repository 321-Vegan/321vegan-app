import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/link_row.dart';

/// Why a brand is to avoid, then its sources: the "[1]" of the text are too
/// small to tap.
class BoycottReason extends StatelessWidget {
  final BoycottMatch match;

  const BoycottReason({super.key, required this.match});

  /// "theguardian.com", of the original for a page saved on web.archive.org.
  static String siteOf(String url) {
    final archived = RegExp(r'^https?://web\.archive\.org/web/[^/]+/(.+)$')
        .firstMatch(url)
        ?.group(1);
    final host = Uri.parse(archived ?? url).host;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  Widget build(BuildContext context) {
    final reason = match.displayReason(english: LanguageService.isEnglish);
    final style = AppTextStyles.bodyRegular15.copyWith(height: 1.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: style,
            children: [
              for (final part in _parts(reason))
                TextSpan(
                  text: part.text,
                  style: part.isNumber
                      ? AppTextStyles.bodyBold11
                          .copyWith(color: Colors.grey[600])
                      : null,
                ),
            ],
          ),
        ),
        if (match.sources.isNotEmpty) SizedBox(height: 12.h),
        for (final (i, url) in match.sources.indexed)
          LinkRow(
            prefix: '[${i + 1}]',
            label: siteOf(url),
            url: url,
            semanticsLabel:
                '${context.l10n.resultSource(i + 1)}, ${siteOf(url)}',
          ),
      ],
    );
  }

  /// The text, its "[1]" apart.
  static Iterable<({String text, bool isNumber})> _parts(String reason) sync* {
    var end = 0;
    for (final number in RegExp(r'\[\d+\]').allMatches(reason)) {
      yield (text: reason.substring(end, number.start), isNumber: false);
      yield (text: number[0]!, isNumber: true);
      end = number.end;
    }
    yield (text: reason.substring(end), isNumber: false);
  }
}
