import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../helpers/legal_links.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_text_styles.dart';

/// A piece of a [ConsentCheckbox] label: plain text, or a link opened in
/// the browser when [url] is set.
class ConsentText {
  final String text;
  final String? url;

  const ConsentText(this.text, {this.url});
}

/// A consent given at registration or in the terms sheet: a squircle box
/// and its label, which can hold links, with an optional [detail] below in
/// grey. Tapping the label ticks the box, tapping a link opens it.
class ConsentCheckbox extends StatefulWidget {
  final bool value;

  /// Null to disable the box (e.g. while sending).
  final ValueChanged<bool>? onChanged;
  final List<ConsentText> label;
  final String? detail;

  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.detail,
  });

  @override
  State<ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<ConsentCheckbox> {
  // One per piece of the label, null for plain text
  late List<TapGestureRecognizer?> _recognizers = _createRecognizers();

  List<TapGestureRecognizer?> _createRecognizers() => [
        for (final piece in widget.label)
          piece.url == null
              ? null
              : (TapGestureRecognizer()
                ..onTap = () => openLegalPage(piece.url!)),
      ];

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer?.dispose();
    }
  }

  @override
  void didUpdateWidget(ConsentCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals([for (final p in oldWidget.label) p.url],
        [for (final p in widget.label) p.url])) {
      _disposeRecognizers();
      _recognizers = _createRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final style = AppTextStyles.bodyRegular15.copyWith(height: 1.4);
    final onChanged = widget.onChanged;
    final checked = widget.value;

    return MergeSemantics(
      child: Semantics(
        checked: checked,
        enabled: onChanged != null,
        child: Opacity(
          opacity: onChanged == null ? 0.5 : 1,
          child: InkWell(
            onTap: onChanged == null ? null : () => onChanged(!checked),
            customBorder: squircleBorder(radius: 16.r),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // As tall as the first line of the label
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 63.sp,
                    height: 63.sp,
                    decoration: ShapeDecoration(
                      color: checked ? primary : Colors.white,
                      shape: squircleBorder(
                        radius: 16.r,
                        side: BorderSide(
                          color: checked ? primary : Colors.grey[400]!,
                          width: 2,
                        ),
                      ),
                    ),
                    child: checked
                        ? Icon(Icons.check, size: 44.sp, color: Colors.white)
                        : null,
                  ),
                  SizedBox(width: 24.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            style: style,
                            children: [
                              for (var i = 0; i < widget.label.length; i++)
                                TextSpan(
                                  text: widget.label[i].text,
                                  recognizer: _recognizers[i],
                                  style: _recognizers[i] == null
                                      ? null
                                      : style.copyWith(
                                          color: primary,
                                          fontWeight: FontWeight.w600,
                                          decoration: TextDecoration.underline,
                                          decorationColor: primary,
                                        ),
                                ),
                            ],
                          ),
                        ),
                        if (widget.detail != null) ...[
                          SizedBox(height: 4.h),
                          Text(
                            widget.detail!,
                            style: AppTextStyles.bodyRegular13.copyWith(
                              color: Colors.grey[600],
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
