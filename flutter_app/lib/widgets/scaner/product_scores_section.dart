import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/product_scores.dart';
import 'package:vegan_app/pages/app_pages/Profile/subscription_page.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/services/open_food_facts_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_shapes.dart';
import 'package:vegan_app/widgets/scaner/score_badge.dart';
import 'package:vegan_app/widgets/shared/link_row.dart';

/// Shows Nutriscore + Green-score inline in a scan-result card.
///
/// When [paywalled] and not subscribed, non-subscribers get a few free
/// reveals per week before a blurred "Débloquer" overlay shows.
class ProductScoresSection extends StatefulWidget {
  final String barcode;
  final bool isSubscribed;
  final bool enabled;
  final bool paywalled;
  final VoidCallback? onDisable;

  const ProductScoresSection({
    super.key,
    required this.barcode,
    required this.isSubscribed,
    this.enabled = true,
    this.paywalled = true,
    this.onDisable,
  });

  @override
  State<ProductScoresSection> createState() => _ProductScoresSectionState();
}

class _ProductScoresSectionState extends State<ProductScoresSection> {
  ProductScores? _scores;
  bool _loading = true;
  // Scores visible to a non-subscriber (free reveal granted, or nothing to paywall).
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) {
      _initForBarcode();
    } else {
      setState(() => _loading = false);
    }
  }

  @override
  void didUpdateWidget(ProductScoresSection old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) return;

    if (old.barcode != widget.barcode) {
      setState(() {
        _scores = null;
        _unlocked = false;
        _loading = true;
      });
      _initForBarcode();
    }
    if (!old.isSubscribed && widget.isSubscribed && _scores == null) {
      setState(() => _loading = true);
      _fetchScores();
    }
    if (!old.enabled && widget.enabled && _scores == null) {
      setState(() => _loading = true);
      _initForBarcode();
    }
  }

  /// Scores cached on a past scan-history entry for this barcode, if any,
  /// so a re-scan of the same product doesn't hit OpenFoodFacts again.
  Future<ProductScores> _getScores(String barcode) async {
    final cached = await PreferencesHelper.getCachedScores(barcode);
    if (cached != null) return cached;
    return OpenFoodFactsService.fetchScores(barcode);
  }

  Future<void> _initForBarcode() async {
    if (widget.isSubscribed || !widget.paywalled) {
      _fetchScores();
      return;
    }
    // Fetch first: a product with no score doesn't consume a free reveal.
    final scores = await _getScores(widget.barcode);
    if (!mounted) return;
    final hasScores =
        scores.nutriscoreGrade != null || scores.ecoscoreGrade != null;
    if (!hasScores) {
      setState(() {
        _scores = scores;
        _unlocked = true;
        _loading = false;
      });
      return;
    }
    final remaining =
        await PreferencesHelper.useFreeScoreReveal(widget.barcode);
    if (!mounted) return;
    setState(() {
      _scores = scores;
      _unlocked = remaining != null;
      _loading = false;
    });
  }

  Future<void> _fetchScores() async {
    final scores = await _getScores(widget.barcode);
    if (mounted) {
      setState(() {
        _scores = scores;
        _loading = false;
      });
    }
  }

  void _openSubscriptionPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => const SubscriptionPage(source: 'Scores (scan)')),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => _ScoresInfoDialog(
        onDisable: () {
          Navigator.of(context).pop();
          widget.onDisable?.call();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    final unlocked =
        widget.isSubscribed || !widget.paywalled || _unlocked || _loading;
    return unlocked ? _buildScores() : _buildLockedOverlay();
  }

  Widget _buildScores() {
    if (_loading) {
      return SizedBox(
        width: 48.w,
        height: 48.w,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          semanticsLabel: context.l10n.scoresLoading,
        ),
      );
    }
    final hasScores = _scores != null &&
        (_scores!.hasNutriscore || _scores!.hasEcoscore);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          button: true,
          hint: context.l10n.scoresMore,
          child: GestureDetector(
            onTap: _showInfoDialog,
            child: ScoreBadges(
              nutriscoreGrade: _scores?.nutriscoreGrade,
              ecoscoreGrade: _scores?.ecoscoreGrade,
              scale: 0.75,
              direction: Axis.vertical,
            ),
          ),
        ),
        if (hasScores) const ScoresSource(),
      ],
    );
  }

  /// Blurred fake badges with a "Débloquer" pill overlaid on top — same
  /// pattern as the scan-history page's score paywall.
  Widget _buildLockedOverlay() {
    // The badges behind the blur are fake: never read out.
    return Semantics(
      container: true,
      button: true,
      label: context.l10n.scoresUnlockSpoken,
      onTap: _openSubscriptionPage,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _openSubscriptionPage,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: const IgnorePointer(
                child: ScoreBadges(
                  nutriscoreGrade: 'a',
                  ecoscoreGrade: 'a-plus',
                  scale: 0.75,
                  direction: Axis.vertical,
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
              decoration: ShapeDecoration(
                color: kAccentYellow,
                shape: squircleBorder(radius: 30.r),
              ),
              child: Text(
                context.l10n.scoresUnlock,
                style: TextStyle(
                  fontSize: 28.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _ScoresInfoDialog extends StatelessWidget {
  final VoidCallback onDisable;

  const _ScoresInfoDialog({required this.onDisable});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final site = LanguageService.isEnglish
        ? 'https://world.openfoodfacts.org'
        : 'https://fr.openfoodfacts.org';

    return Dialog(
      shape: squircleBorder(radius: 24.r),
      child: Padding(
        padding: EdgeInsets.all(28.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.info_outline, size: 80.sp, color: primary),
            ),
            SizedBox(height: 20.h),
            Text(
              'Nutriscore & Green-score®',
              style: TextStyle(
                fontSize: 52.sp,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),
            Text(
              context.l10n.scoresInfoMessage,
              style: TextStyle(
                fontSize: 38.sp,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12.h),
            LinkRow(
              icon: Icons.open_in_new,
              label: 'openfoodfacts.org',
              url: 'https://world.openfoodfacts.org',
              color: primary,
            ),
            SizedBox(height: 6.h),
            LinkRow(
              icon: Icons.open_in_new,
              label: context.l10n.scoresInfoNutri,
              url: '$site/nutriscore',
              color: primary,
            ),
            SizedBox(height: 6.h),
            LinkRow(
              icon: Icons.open_in_new,
              label: context.l10n.scoresInfoGreen,
              url: '$site/green-score',
              color: primary,
            ),
            SizedBox(height: 28.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 18.h),
                  shape: squircleBorder(radius: 14.r),
                  elevation: 0,
                ),
                child: Text(
                  context.l10n.commonClose,
                  style: TextStyle(
                    fontSize: 42.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SizedBox(height: 10.h),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: onDisable,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey.shade500,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                child: Text(
                  context.l10n.scoresDisable,
                  style: TextStyle(fontSize: 36.sp),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
