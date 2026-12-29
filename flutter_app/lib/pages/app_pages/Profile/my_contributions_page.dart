import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:vegan_app/helpers/restaurant_drafts.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/widgets/restaurants/create_restaurant_page.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_drafts_list.dart';
import 'package:vegan_app/models/product_rating.dart';
import 'package:vegan_app/models/restaurants/restaurant.dart';
import 'package:vegan_app/models/restaurants/restaurant_review.dart';
import 'package:vegan_app/models/restaurants/restaurant_suggestion.dart';
import 'package:vegan_app/services/api_service.dart';
import 'package:vegan_app/services/restaurant_api_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_detail_page.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_labels.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_list_card.dart';
import 'package:vegan_app/widgets/reviews/product_ratings_sheet.dart';
import 'package:vegan_app/widgets/reviews/rating_status_chip.dart';
import 'package:vegan_app/widgets/reviews/review_card.dart';
import 'package:vegan_app/widgets/shared/app_background.dart';
import 'package:vegan_app/widgets/shared/app_dialog.dart';
import 'package:vegan_app/widgets/shared/app_card.dart';
import 'package:vegan_app/widgets/shared/paginated_list_view.dart';
import 'package:vegan_app/widgets/shared/tag_chip.dart';
import 'package:vegan_app/services/language_service.dart';

const _pageSize = 20;

/// Full-screen page gathering what the current user contributed, one tab
/// per kind: product ratings, restaurant reviews, restaurants created and
/// restaurant changes proposed, each with its moderation status. Pushed
/// from Settings, and on the [placesTab] or [suggestionsTab] from a
/// moderation notification whose place is gone.
class MyContributionsPage extends StatelessWidget {
  /// Index of the "Lieux" tab (restaurants created).
  static const int placesTab = 2;

  /// Index of the "Propositions" tab (edit suggestions sent).
  static const int suggestionsTab = 3;

  final int initialTab;

  const MyContributionsPage({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(context.l10n.settingsMyContributions, style: AppTextStyles.baloo22),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: kTextPrimary,
            bottom: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              tabs: [
                Tab(text: context.l10n.contribRatings),
                Tab(text: context.l10n.contribReviews),
                Tab(text: context.l10n.settingsPlaces),
                Tab(text: context.l10n.contribSuggestions),
              ],
            ),
          ),
          body: const SafeArea(
            top: false,
            child: TabBarView(
              children: [
                _ProductRatingsTab(),
                _RestaurantReviewsTab(),
                _RestaurantsTab(),
                _SuggestionsTab(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Name (and city) of the rated item above a review card, with a chevron.
Widget _itemHeader(String title, String? subtitle) {
  return Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.baloo17),
            if (subtitle != null) ...[
              SizedBox(height: 4.h),
              Text(subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLight15),
            ],
          ],
        ),
      ),
      SizedBox(width: 16.w),
      Icon(Icons.arrow_forward_ios, size: 32.sp, color: Colors.grey[400]),
    ],
  );
}

/// Opens a restaurant's page from its id (the lists only carry part of
/// it), then [onClosed] (e.g. to reload a review edited there).
Future<void> _openRestaurant(
  BuildContext context,
  int restaurantId,
  VoidCallback onClosed,
) async {
  final restaurant = await RestaurantApiService.getRestaurant(restaurantId);
  if (!context.mounted) return;
  if (restaurant == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.l10n.restaurantGone),
      backgroundColor: kSemanticError,
    ));
    return;
  }
  await RestaurantDetailPage.open(context, restaurant);
  onClosed();
}

// ── Product ratings ─────────────────────────────────────────────────────────

class _ProductRatingsTab extends StatelessWidget {
  const _ProductRatingsTab();

  @override
  Widget build(BuildContext context) {
    return PaginatedListView<ProductRating>(
      loadPage: (page) async {
        final result = await ApiService.getMyProductRatings(
            page: page, pageSize: _pageSize);
        return result == null
            ? null
            : (items: result.items, pages: result.pages);
      },
      emptyTitle: context.l10n.contribNoRating,
      emptySubtitle:
          context.l10n.contribNoRatingDetail,
      errorTitle: context.l10n.contribRatingsFailed,
      itemBuilder: (context, rating, reload) => ReviewCard(
        nickname: rating.userNickname,
        showAuthor: false,
        rating: rating.rating,
        comment: rating.comment,
        date: rating.createdAt,
        badge: RatingStatusChip(status: rating.status),
        header: _itemHeader(rating.productName ?? rating.ean, rating.brandName),
        onTap: () async {
          await showProductRatingsSheet(
            context,
            ean: rating.ean,
            productName: rating.productName,
            brandName: rating.brandName,
          );
          // The rating may have been edited in the sheet
          reload();
        },
      ),
    );
  }
}

// ── Restaurant reviews ──────────────────────────────────────────────────────

class _RestaurantReviewsTab extends StatelessWidget {
  const _RestaurantReviewsTab();

  @override
  Widget build(BuildContext context) {
    return PaginatedListView<RestaurantReview>(
      loadPage: (page) =>
          RestaurantApiService.getMyReviews(page: page, pageSize: _pageSize),
      emptyTitle: context.l10n.contribNoReview,
      emptySubtitle:
          context.l10n.contribNoReviewDetail,
      errorTitle: context.l10n.contribReviewsFailed,
      itemBuilder: (context, review, reload) => ReviewCard(
        nickname: review.userNickname,
        showAuthor: false,
        rating: review.rating,
        comment: review.comment,
        date: review.createdAt,
        badge: RatingStatusChip(status: review.status),
        header: _itemHeader(
            review.restaurantName ?? context.l10n.placeRestaurant, review.restaurantCity),
        onTap: () => _openRestaurant(context, review.restaurantId, reload),
      ),
    );
  }
}

// ── Restaurants created ─────────────────────────────────────────────────────

class _RestaurantsTab extends StatefulWidget {
  const _RestaurantsTab();

  @override
  State<_RestaurantsTab> createState() => _RestaurantsTabState();
}

/// The restaurants created, with the drafts saved on this device above.
class _RestaurantsTabState extends State<_RestaurantsTab> {
  List<RestaurantDraft> _drafts = [];

  /// Changed to reload the list once a draft is sent.
  int _listVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadDrafts();
  }

  Future<void> _loadDrafts() async {
    final drafts = await RestaurantDrafts.all();
    if (mounted) setState(() => _drafts = drafts);
  }

  Future<void> _openDraft(RestaurantDraft draft) async {
    final lat = (draft.fields['latitude'] as num?)?.toDouble();
    final lng = (draft.fields['longitude'] as num?)?.toDouble();
    final created = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) => CreateRestaurantPage(
          // Where the pin picker starts without a position: France
          mapCenter: lat != null && lng != null
              ? LatLng(lat, lng)
              : const LatLng(46.2276, 2.2137),
          draft: draft,
        ),
      ),
    );
    if (!mounted) return;
    await _loadDrafts();
    if (created != true || !mounted) return;
    setState(() => _listVersion++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.placeSent),
        backgroundColor: kSemanticSuccess,
      ),
    );
  }

  Future<void> _deleteDraft(RestaurantDraft draft) async {
    if (await confirmDeleteRestaurantDraft(context, draft)) _loadDrafts();
  }

  Widget? _buildDrafts() {
    if (_drafts.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.l10n.contribDrafts, style: AppTextStyles.bodyBold15),
        SizedBox(height: 18.h),
        for (final draft in _drafts) ...[
          RestaurantDraftCard(
            draft: draft,
            onTap: () => _openDraft(draft),
            onDelete: () => _deleteDraft(draft),
          ),
          SizedBox(height: 18.h),
        ],
        SizedBox(height: 18.h),
        Text(context.l10n.settingsSent, style: AppTextStyles.bodyBold15),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PaginatedListView<Restaurant>(
      key: ValueKey(_listVersion),
      header: _buildDrafts(),
      loadPage: (page) => RestaurantApiService.getMyRestaurants(
          page: page, pageSize: _pageSize),
      emptyTitle: context.l10n.contribNoPlace,
      emptySubtitle:
          context.l10n.contribNoPlaceDetail,
      errorTitle: context.l10n.contribPlacesFailed,
      itemBuilder: (context, restaurant, reload) => RestaurantListCard(
        restaurant: restaurant,
        // A refused restaurant is no longer available to open
        onTap: restaurant.isRejected
            ? null
            : () => _openRestaurant(context, restaurant.id, reload),
        badges: [
          if (restaurant.isRejected)
            TagChip(label: context.l10n.contribRejected, color: kSemanticError)
          else if (restaurant.validated)
            TagChip(
              label: context.l10n.contribApproved,
              color: kSemanticSuccess,
              backgroundColor: kPrimaryTag,
            )
          else
            TagChip(
              label: context.l10n.contribPending,
              color: kAccentYellow,
              backgroundColor: kSecondaryTag,
            ),
          VeganStatusChip(isFullyVegan: restaurant.isFullyVegan),
        ],
        footer: restaurant.rejectionReason != null
            ? Text(context.l10n.contribReason(restaurant.rejectionReason!),
                style:
                    AppTextStyles.bodyRegular13.copyWith(color: kSemanticError))
            : restaurant.contacted && !restaurant.validated
                ? Text(restaurantContactedText,
                    style: AppTextStyles.bodyRegular13
                        .copyWith(color: Colors.grey[600]))
                : null,
      ),
    );
  }
}

// ── Suggestions ─────────────────────────────────────────────────────────────

/// Restaurant fields in words, for the list of changes.
Map<String, String> get _fieldLabels => {
  'name': l10n.fieldName,
  'address': l10n.fieldAddress,
  'city': l10n.fieldCity,
  'country': l10n.fieldCountry,
  'latitude': l10n.fieldPosition,
  'longitude': l10n.fieldPosition,
  'description': l10n.fieldDescription,
  'vegan_status': l10n.fieldStatus,
  'vegan_options_details': l10n.fieldOptions,
  'has_gluten_free_options': l10n.fieldGlutenFree,
  'tags': l10n.fieldType,
  'service_options': l10n.fieldServices,
  'plant_milk_surcharge': l10n.fieldPlantMilk,
  'serves_hot_drinks': l10n.fieldPlantMilk,
  'has_storefront': l10n.fieldShop,
  'service_area': l10n.fieldArea,
  'entrance_access': l10n.fieldAccess,
  'has_toilets': l10n.fieldToilets,
  'has_accessible_toilets': l10n.fieldAccess,
  'accessibility_note': l10n.fieldAccess,
  'opening_hours': l10n.fieldHours,
  'opening_hours_note': l10n.fieldHours,
  'stops': l10n.fieldStops,
  'phone': l10n.fieldPhone,
  'website': l10n.fieldSite,
  'facebook': 'Facebook',
  'instagram': 'Instagram',
  'menu_url': l10n.fieldMenu,
  'operating_status': l10n.fieldOpening,
  'closed_from': l10n.fieldClosing,
  'closed_until': l10n.fieldClosing,
  'closure_note': l10n.fieldClosing,
  'remove_photo_ids': l10n.fieldPhotos,
  'featured_photo_id': l10n.fieldMainPhoto,
};

class _SuggestionsTab extends StatelessWidget {
  const _SuggestionsTab();

  @override
  Widget build(BuildContext context) {
    return PaginatedListView<RestaurantSuggestion>(
      loadPage: (page) => RestaurantApiService.getMySuggestions(
          page: page, pageSize: _pageSize),
      emptyTitle: context.l10n.contribNoSuggestion,
      emptySubtitle: context.l10n.contribNoSuggestionDetail,
      errorTitle: context.l10n.contribSuggestionsFailed,
      itemBuilder: (context, suggestion, reload) =>
          _SuggestionCard(suggestion: suggestion, onWithdrawn: reload),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  final RestaurantSuggestion suggestion;
  final VoidCallback onWithdrawn;

  const _SuggestionCard({required this.suggestion, required this.onWithdrawn});

  Future<void> _withdraw(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: context.l10n.contribWithdrawTitle,
      message: context.l10n.contribWithdrawMessage,
      confirmLabel: context.l10n.commonRemove,
      destructive: true,
    );
    if (!confirmed) return;
    final ok = await RestaurantApiService.withdrawSuggestion(suggestion.id);
    if (!context.mounted) return;
    if (ok) {
      onWithdrawn();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.l10n.contribWithdrawFailed),
        backgroundColor: kSemanticError,
      ));
    }
  }

  Widget _statusChip() {
    return switch (suggestion.status) {
      RestaurantSuggestion.statusApproved => TagChip(
          label: l10n.contribApplied,
          color: kSemanticSuccess,
          backgroundColor: kPrimaryTag,
        ),
      RestaurantSuggestion.statusPartiallyApproved => TagChip(
          label: l10n.contribAppliedPartly,
          color: kSemanticSuccess,
          backgroundColor: kPrimaryTag,
        ),
      RestaurantSuggestion.statusRejected => TagChip(
          label: l10n.contribRefused,
          color: kSemanticError,
        ),
      _ => TagChip(
          label: l10n.contribPending,
          color: kAccentYellow,
          backgroundColor: kSecondaryTag,
        ),
    };
  }

  String get _summary => switch (suggestion.kind) {
        RestaurantSuggestion.kindDuplicate =>
          l10n.contribDuplicate(suggestion.duplicateOfName ?? l10n.contribOtherPlace),
        RestaurantSuggestion.kindNoVeganOption => l10n.contribNoVegan,
        _ => l10n.contribChanged({for (final field in suggestion.changes.keys) _fieldLabels[field] ?? field}.join(', ')),
      };

  @override
  Widget build(BuildContext context) {
    final isPending = suggestion.status == RestaurantSuggestion.statusPending;
    return AppCard(
      radius: 36.r,
      padding: EdgeInsets.all(30.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  suggestion.restaurantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.baloo17,
                ),
              ),
              SizedBox(width: 16.w),
              _statusChip(),
            ],
          ),
          SizedBox(height: 8.h),
          Text(_summary, style: AppTextStyles.bodyRegular15),
          if (suggestion.comment != null) ...[
            SizedBox(height: 8.h),
            Text(context.l10n.commonQuoted(suggestion.comment!),
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: Colors.grey[600])),
          ],
          if (suggestion.rejectionReason != null) ...[
            SizedBox(height: 8.h),
            Text(context.l10n.contribReason(suggestion.rejectionReason!),
                style: AppTextStyles.bodyRegular13
                    .copyWith(color: kSemanticError)),
          ],
          SizedBox(height: 12.h),
          Row(
            children: [
              if (suggestion.createdAt != null)
                Text(
                  DateFormat.yMMMd(LanguageService.formatLocale).format(suggestion.createdAt!),
                  style: AppTextStyles.bodyRegular13
                      .copyWith(color: Colors.grey[500]),
                ),
              const Spacer(),
              if (isPending)
                TextButton(
                  onPressed: () => _withdraw(context),
                  child: Text(context.l10n.commonRemove),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
