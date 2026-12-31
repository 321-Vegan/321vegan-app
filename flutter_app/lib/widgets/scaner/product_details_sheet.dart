import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/database_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/models/brand_tree.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/services/analytics_service.dart';
import 'package:vegan_app/services/subscription_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/reviews/product_ratings_sheet.dart';
import 'package:vegan_app/widgets/reviews/star_rating.dart';
import 'package:vegan_app/widgets/scaner/boycott_reason.dart';
import 'package:vegan_app/widgets/scaner/brand_answer_photo.dart';
import 'package:vegan_app/widgets/scaner/brand_graph.dart';
import 'package:vegan_app/widgets/scaner/product_scores_section.dart';
import 'package:vegan_app/widgets/shared/app_button.dart';
import 'package:vegan_app/widgets/shared/bottom_sheet_shell.dart';

/// What there is to say about a scanned product besides the verdict, for its
/// card (is there anything?) and its details sheet.
class ProductDetails {
  final ScanResult product;
  final bool showBoycott;
  final bool showScores;

  /// Null while unknown (loading, offline).
  final ({double average, int count})? rating;

  const ProductDetails(
    this.product, {
    this.showBoycott = true,
    this.showScores = true,
    this.rating,
  });

  ProductDetails copyWith({
    ScanResult? product,
    ({double average, int count})? rating,
  }) =>
      ProductDetails(
        product ?? this.product,
        showBoycott: showBoycott,
        showScores: showScores,
        rating: rating ?? this.rating,
      );

  bool get _isVegan => product.status == ScanStatus.vegan;

  /// Why the brand is to avoid: only said of a product one could buy.
  BoycottMatch? get avoid => _isVegan && showBoycott && product.brand.isNotEmpty
      ? BoycottData.findBrand(product.brand)
      : null;

  /// Biodynamic products aren't considered vegan: not rated.
  bool get isRated => _isVegan && !product.biodynamic;

  bool get hasScores => _isVegan && showScores && product.hasScores;

  bool get isEmpty =>
      avoid == null &&
      !isRated &&
      !hasScores &&
      !product.biodynamic &&
      product.brandGroup == null &&
      product.brandAnswer == null;
}

/// Everything about a scanned product, from "Voir tous les détails" on its
/// card or from the scan history. [details] changes while it is open: the
/// rating and the brand's reply come from the API, after the result.
Future<void> showProductDetailsSheet(
  BuildContext context, {
  required ValueListenable<ProductDetails> details,
  Future<BrandGroupData> Function(BrandGroup)? loadGroup,
  VoidCallback? onRatingsClosed,
  VoidCallback? onScoresDisable,
  bool fromHistory = false,
}) {
  AnalyticsService.event('Scan', 'Détails ouverts',
      name: fromHistory ? 'Historique' : 'Scan');
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ValueListenableBuilder(
      valueListenable: details,
      builder: (_, details, __) => ProductDetailsSheet(
        details: details,
        loadGroup: loadGroup,
        onRatingsClosed: onRatingsClosed,
        onScoresDisable: onScoresDisable,
        fromHistory: fromHistory,
      ),
    ),
  );
}

class ProductDetailsSheet extends StatelessWidget {
  final ProductDetails details;

  /// Defaults to the local database.
  final Future<BrandGroupData> Function(BrandGroup)? loadGroup;

  /// The user may have rated.
  final VoidCallback? onRatingsClosed;
  final VoidCallback? onScoresDisable;
  final bool fromHistory;

  const ProductDetailsSheet({
    super.key,
    required this.details,
    this.loadGroup,
    this.onRatingsClosed,
    this.onScoresDisable,
    this.fromHistory = false,
  });

  ScanResult get _product => details.product;

  Future<void> _openRatings(BuildContext context) async {
    await showProductRatingsSheet(
      context,
      ean: _product.code,
      productName: _product.name.isNotEmpty
          ? _product.name
          : context.l10n.commonUnknownProduct,
      brandName: _product.brand.isNotEmpty
          ? _product.brand
          : context.l10n.commonUnknownBrand,
    );
    onRatingsClosed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final sections = [
      if (details.isRated) _buildRating(context),
      if (_product.brandAnswer case final answer?)
        _buildAnswer(context, answer),
      if (_product.brandGroup case final group?) _buildGroup(context, group),
      if (details.avoid case final match?) _buildAvoid(context, match),
      if (_product.biodynamic) _buildBiodynamic(context),
      if (details.hasScores) _buildScores(context),
    ];
    return BottomSheetShell(
      padding: EdgeInsets.only(top: 24.h),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              60.w, 0, 60.w, MediaQuery.paddingOf(context).bottom + 60.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                container: true,
                header: true,
                child: Text(
                  _product.name.isNotEmpty
                      ? _product.name
                      : context.l10n.commonUnknownProduct,
                  style: AppTextStyles.baloo22,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                _product.brand.isNotEmpty
                    ? _product.brand
                    : context.l10n.commonUnknownBrand,
                style: AppTextStyles.bodyRegular15
                    .copyWith(color: Colors.grey[600]),
              ),
              for (final section in sections) ...[
                SizedBox(height: 45.h),
                const Divider(height: 1, color: kBorderDefault),
                SizedBox(height: 45.h),
                section,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({
    IconData? icon,
    Color? color,
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 60.sp, color: color ?? Colors.grey[700]),
                SizedBox(width: 21.w),
              ],
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.baloo17
                      .copyWith(color: color ?? kTextPrimary),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 18.h),
        ...children,
      ],
    );
  }

  Widget _text(String text) => Text(
        text,
        style: AppTextStyles.bodyRegular15
            .copyWith(color: Colors.grey[700], height: 1.4),
      );

  Widget _buildRating(BuildContext context) {
    final rating = details.rating;
    final hasRatings = rating != null && rating.count > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasRatings)
          MergeSemantics(
            child: Row(
              children: [
                // Said by the stars
                ExcludeSemantics(
                  child: Text(formatRatingAverage(rating.average),
                      style: AppTextStyles.baloo33),
                ),
                SizedBox(width: 24.w),
                StarRating(value: rating.average, size: 66.sp),
                SizedBox(width: 24.w),
                Expanded(
                  child: Text(
                    formatRatingCount(rating.count),
                    style: AppTextStyles.bodyMedium15
                        .copyWith(color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          )
        // Unknown (offline): not "no ratings yet"
        else if (rating != null)
          _text(context.l10n.resultNoRating),
        if (rating != null) SizedBox(height: 24.h),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            label: hasRatings
                ? context.l10n.resultReviews
                : context.l10n.resultRate,
            compact: true,
            icon: Icons.star_rounded,
            backgroundColor: kAccentYellow,
            onPressed: () => _openRatings(context),
          ),
        ),
      ],
    );
  }

  Widget _buildAvoid(BuildContext context, BoycottMatch match) {
    return _section(
      icon: Icons.thumb_down,
      color: kSemanticError,
      title: context.l10n.resultAvoidBrand,
      children: [
        if (match.groupName case final group?) ...[
          Text(context.l10n.resultBrandGroup(group),
              style: AppTextStyles.bodyBold15),
          SizedBox(height: 12.h),
        ],
        BoycottReason(match: match),
        SizedBox(height: 24.h),
        Text(
          context.l10n.resultAvoidDetail,
          style: AppTextStyles.bodyRegular13.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildBiodynamic(BuildContext context) {
    return _section(
      icon: Icons.thumb_down,
      color: kSemanticError,
      title: context.l10n.resultBiodynamic,
      children: [
        _text(context.l10n.resultBiodynamicWhat),
        SizedBox(height: 18.h),
        _text(context.l10n.resultBiodynamicWhy),
      ],
    );
  }

  Widget _buildGroup(BuildContext context, BrandGroup group) {
    return _section(
      icon: Icons.hub_outlined,
      title: group.isRoot
          ? context.l10n.brandGroupOwn(group.brandCount)
          : context.l10n.brandGroupOf(
              group.root.name, context.l10n.brandGroupBrands(group.brandCount)),
      children: [
        _GroupGraph(
          // Changes if the API corrects the brand
          key: ValueKey(group.brand.id),
          group: group,
          load: loadGroup ?? DatabaseHelper.instance.brandGroupData,
        ),
      ],
    );
  }

  Widget _buildAnswer(BuildContext context, String answer) {
    return _section(
      icon: Icons.chat_outlined,
      title: context.l10n.brandAnswerTitle,
      children: [
        _text(context.l10n.brandAnswerMessage),
        SizedBox(height: 24.h),
        BrandAnswerPhoto(brandAnswer: answer),
      ],
    );
  }

  Widget _buildScores(BuildContext context) {
    return _section(
      icon: Icons.info_outline,
      title: context.l10n.resultScores,
      children: [
        SizedBox(height: 6.h),
        Center(
          child: ProductScoresSection(
            barcode: _product.code,
            isSubscribed: SubscriptionService.isSubscribed,
            large: true,
            usesFreeReveal: !fromHistory,
            paywallSource:
                fromHistory ? 'Scores (historique)' : 'Scores (scan)',
          ),
        ),
        SizedBox(height: 30.h),
        ScoresInfo(
          onDisable: () {
            Navigator.of(context).pop();
            onScoresDisable?.call();
          },
        ),
      ],
    );
  }
}

/// The graph of the group of the brand, once read.
class _GroupGraph extends StatefulWidget {
  final BrandGroup group;
  final Future<BrandGroupData> Function(BrandGroup) load;

  const _GroupGraph({super.key, required this.group, required this.load});

  @override
  State<_GroupGraph> createState() => _GroupGraphState();
}

class _GroupGraphState extends State<_GroupGraph> {
  late final Future<BrandGroupData> _data = widget.load(widget.group);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) return const SizedBox.shrink();
        return BrandGraph(
          members: data.members,
          products: data.products,
          scanned: widget.group.brand,
        );
      },
    );
  }
}
