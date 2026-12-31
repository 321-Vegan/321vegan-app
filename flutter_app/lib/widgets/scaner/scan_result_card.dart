import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/scaner/avoid_label.dart';
import 'package:vegan_app/widgets/shared/app_card.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

/// Shared shell for scan-result cards (vegan / non-vegan / pending
/// validation): colored border, name/brand, status row, optional
/// [scores] and [extraRows].
class ScanResultCard extends StatelessWidget {
  /// Empty when unknown, like [brand].
  final String name;
  final String brand;
  final Color accentColor;
  final Widget statusIcon;
  final String statusLabel;

  /// Extra detail appended after [statusLabel] (e.g. the reason a product
  /// was rejected) in a smaller size than the label itself.
  final String? statusDetail;
  final Widget? scores;
  final List<Widget> extraRows;

  /// "À éviter" next to the brand.
  final bool avoid;

  /// Opens everything there is to know about the product, from anywhere on
  /// the card. Null when there is nothing more to say.
  final VoidCallback? onDetails;

  /// The brand replied about this product: worth saying before opening them.
  final bool hasBrandAnswer;

  /// What to read out with the result besides the status: the warnings
  /// shown elsewhere on the page ([warningsOf]), and the card's own tags
  /// that change its meaning ("À éviter", "Biodynamie").
  final List<String> spokenNotes;

  const ScanResultCard({
    super.key,
    required this.name,
    required this.brand,
    required this.accentColor,
    required this.statusIcon,
    required this.statusLabel,
    this.statusDetail,
    this.scores,
    this.extraRows = const [],
    this.avoid = false,
    this.onDetails,
    this.hasBrandAnswer = false,
    this.spokenNotes = const [],
  });

  /// Short version of the warning boxes shown above the card.
  static List<String> warningsOf(AppLocalizations l10n, ScanResult product) => [
        if (product.hasNonVeganOldRecipe) l10n.resultOldRecipeSpoken,
        if (product.isEan8 && product.status != ScanStatus.unknown)
          l10n.resultSeveralProductsSpoken,
      ];

  /// "Non-végane : lait. Biscuits, Marque": the verdict first, since a
  /// screen reader can be cut short. An unknown name or brand is left out,
  /// as is the barcode standing in for the name of a product not in the
  /// database: it would be read as one huge number (8 digits or more: "1664"
  /// is a real name).
  String _spokenResult(AppLocalizations l10n) {
    final product = [
      if (name.isNotEmpty && !RegExp(r'^\d{8,14}$').hasMatch(name)) name,
      if (brand.isNotEmpty) brand,
    ].join(', ');
    return [
      if (statusDetail case final detail?)
        '$statusLabel${l10n.commonDetail(detail)}'
      else
        statusLabel,
      if (product.isNotEmpty) product,
      ...spokenNotes,
    ].join('. ');
  }

  /// Colored-circle status icon for states without a dedicated asset —
  /// matches the solid-check/solid-close assets' look.
  static Widget circleIcon(IconData icon, Color color, {double? size}) {
    final s = size ?? 64.w;
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: s * 0.6),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The texts summed up by the label are excluded; the rest (scores,
    // buttons) follows it.
    return _ReadOutLoud(
      label: _spokenResult(context.l10n),
      child: GestureDetector(
        onTap: onDetails,
        behavior: HitTestBehavior.opaque,
        // Screen readers have the button at the bottom
        excludeFromSemantics: true,
        child: AppCard(
          radius: 60.r,
          borderColor: accentColor,
          borderWidth: 3,
          padding: EdgeInsets.fromLTRB(
              45.w, 45.w, 45.w, onDetails == null ? 45.w : 0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          name.isNotEmpty
                              ? name
                              : context.l10n.commonUnknownProduct,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.baloo22,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          Flexible(
                            child: ExcludeSemantics(
                              child: Text(
                                brand.isNotEmpty
                                    ? brand
                                    : context.l10n.commonUnknownBrand,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodyRegular15
                                    .copyWith(color: Colors.grey[500]),
                              ),
                            ),
                          ),
                          if (avoid) ...[
                            SizedBox(width: 18.w),
                            // Read out with the result (spokenNotes)
                            const ExcludeSemantics(child: AvoidLabel()),
                          ],
                        ],
                      ),
                      SizedBox(height: 16.h),
                      ExcludeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            statusIcon,
                            SizedBox(width: 16.w),
                            Expanded(
                              child: statusDetail == null
                                  ? Text(
                                      statusLabel,
                                      style: AppTextStyles.bodyBold22
                                          .copyWith(color: accentColor),
                                    )
                                  : Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: statusLabel,
                                            style: AppTextStyles.bodyBold22
                                                .copyWith(color: accentColor),
                                          ),
                                          TextSpan(
                                            text: context.l10n
                                                .commonDetail(statusDetail!),
                                            style: AppTextStyles.bodyRegular15
                                                .copyWith(color: accentColor),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      for (final row in extraRows) ...[
                        SizedBox(height: 16.h),
                        row,
                      ],
                    ],
                  ),
                ),
                if (scores != null) ...[
                  SizedBox(width: 16.w),
                  scores!,
                ],
              ],
            ),
            if (onDetails != null) ...[
              SizedBox(height: 30.h),
              const Divider(height: 1, color: kBorderDefault),
              TapArea(
                onTap: onDetails,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 36.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (hasBrandAnswer) ...[
                        Icon(Icons.chat_outlined,
                            size: 51.sp, color: Colors.grey[700]),
                        SizedBox(width: 15.w),
                      ],
                      Flexible(
                        child: Text(
                          hasBrandAnswer
                              ? context.l10n.resultDetailsAnswer
                              : context.l10n.resultDetails,
                          style: AppTextStyles.bodyMedium15
                              .copyWith(color: Colors.grey[700]),
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          size: 54.sp, color: Colors.grey[700]),
                    ],
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Has the screen reader read [label] by itself when the card appears, and
/// again only if it changes (the API correcting the local result).
///
/// Android: a live region. iOS: VoiceOver's focus moves to the card. There, a
/// live region is only a queued announcement, dropped by any change of layout:
/// a vegan product's scores and rating, loaded right after, cut it before the
/// product's name.
class _ReadOutLoud extends StatefulWidget {
  final String label;
  final Widget child;

  const _ReadOutLoud({required this.label, required this.child});

  @override
  State<_ReadOutLoud> createState() => _ReadOutLoudState();
}

class _ReadOutLoudState extends State<_ReadOutLoud> {
  Timer? _focusTimer;

  static bool get _movesFocus => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _focus();
  }

  @override
  void didUpdateWidget(_ReadOutLoud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label) _focus();
  }

  void _focus() {
    if (!_movesFocus || !SemanticsBinding.instance.semanticsEnabled) return;
    _focusTimer?.cancel();
    // Not right away: VoiceOver first moves away from the "Scannez un
    // produit" text the card replaces. Then as many times as needed: under a
    // sheet (Vegandex product found) or during a page transition (barcode
    // typed in the search page), the card isn't there for VoiceOver yet.
    _focusTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (!SemanticsBinding.instance.semanticsEnabled) return timer.cancel();
      final card = _findNode(
          context.findRenderObject()?.owner?.semanticsOwner?.rootSemanticsNode);
      if (card == null) return;
      timer.cancel();
      card.sendEvent(const FocusSemanticEvent());
    });
  }

  /// The card among what the screen reader can reach, null if it can't.
  SemanticsNode? _findNode(SemanticsNode? node) {
    if (node == null || node.label == widget.label) return node;
    SemanticsNode? found;
    node.visitChildren((child) {
      found = _findNode(child);
      return found == null;
    });
    return found;
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: !_movesFocus,
      label: widget.label,
      child: widget.child,
    );
  }
}
