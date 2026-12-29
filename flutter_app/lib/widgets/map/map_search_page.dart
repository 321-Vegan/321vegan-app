import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:latlong2/latlong.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../helpers/map_search_history.dart';
import '../../models/restaurants/restaurant.dart';
import '../../services/geocoding_service.dart';
import '../../services/restaurant_api_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../restaurants/restaurant_pin.dart';
import '../shared/app_background.dart';
import '../shared/search_field.dart';
import '../shared/tap_area.dart';

/// Full-page search of the map: places/addresses (Nominatim), plus the
/// restaurants matching by name when [includeRestaurants]. Pops with the
/// chosen [PlaceResult] or [Restaurant], or null when left.
class MapSearchPage extends StatefulWidget {
  final String initialQuery;
  final bool includeRestaurants;

  /// Restaurants closest to it come first (the map center).
  final LatLng? center;

  const MapSearchPage({
    super.key,
    this.initialQuery = '',
    this.includeRestaurants = false,
    this.center,
  });

  @override
  State<MapSearchPage> createState() => _MapSearchPageState();
}

class _MapSearchPageState extends State<MapSearchPage> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  List<Restaurant> _restaurants = [];
  List<PlaceResult> _places = [];
  bool _isSearching = false;
  int _requestId = 0;

  /// Shown while nothing is typed; restaurants only on their layer.
  List<MapSearchHistoryEntry> _history = [];

  // Nominatim asks for at least 3 characters; restaurant names can be short.
  static const _minPlaceLength = 3;
  static const _minRestaurantLength = 2;

  int get _minLength =>
      widget.includeRestaurants ? _minRestaurantLength : _minPlaceLength;

  @override
  void initState() {
    super.initState();
    if (_controller.text.trim().length >= _minLength) _search(_controller.text);
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await MapSearchHistory.all();
    if (!mounted) return;
    setState(() => _history = [
          for (final entry in history)
            if (widget.includeRestaurants || !entry.isRestaurant) entry,
        ]);
  }

  Future<void> _choose(Object result) async {
    await MapSearchHistory.add(result);
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < _minLength) {
      _requestId++;
      setState(() {
        _restaurants = [];
        _places = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(value));
  }

  Future<void> _search(String value) async {
    final requestId = ++_requestId;
    setState(() => _isSearching = true);
    final query = value.trim();
    final (restaurants, places) = await (
      widget.includeRestaurants
          ? RestaurantApiService.searchRestaurants(
              query,
              latitude: widget.center?.latitude,
              longitude: widget.center?.longitude,
            )
          : Future.value(<Restaurant>[]),
      query.length >= _minPlaceLength
          ? GeocodingService.search(query, inAppLanguage: true)
          : Future.value(<PlaceResult>[]),
    ).wait;
    // Ignore stale responses from earlier keystrokes
    if (!mounted || requestId != _requestId) return;
    setState(() {
      _restaurants = restaurants ?? [];
      _places = places;
      _isSearching = false;
    });
  }

  /// Lowercased, with any apostrophe as ' (iOS types ’), as the API
  /// search; the same length, so indexes still match [text].
  static String _comparable(String text) =>
      text.toLowerCase().replaceAll(RegExp('[\u2019\u2018\u02bc`\u00b4]'), "'");

  /// Splits [text] into plain/highlighted spans around the first
  /// case-insensitive match of the query, so the typed portion stands out
  /// (e.g. "Mar" in "Marseille").
  List<InlineSpan> _highlightedSpans(String text, TextStyle baseStyle) {
    final matchStyle = baseStyle
        .merge(AppTextStyles.bodyBold15.copyWith(color: kAccentYellow));
    final query = _controller.text.trim();
    final matchIndex =
        query.isEmpty ? -1 : _comparable(text).indexOf(_comparable(query));
    if (matchIndex == -1) return [TextSpan(text: text, style: baseStyle)];

    final matchEnd = matchIndex + query.length;
    return [
      if (matchIndex > 0)
        TextSpan(text: text.substring(0, matchIndex), style: baseStyle),
      TextSpan(text: text.substring(matchIndex, matchEnd), style: matchStyle),
      if (matchEnd < text.length)
        TextSpan(text: text.substring(matchEnd), style: baseStyle),
    ];
  }

  static const double _pinSize = 26;

  /// Same for every row so the texts line up, wide enough for the
  /// restaurant pins (pills with several tags).
  double get _leadingWidth => _restaurants.fold(60.sp,
      (width, r) => math.max(width, RestaurantPin.widthFor(r, _pinSize)));

  Widget _row({
    required Widget leading,
    required String title,
    TextStyle? titleStyle,
    String? subtitle,
    Color? subtitleColor,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return TapArea.ink(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 60.w, vertical: 24.h),
        child: Row(
          children: [
            SizedBox(width: _leadingWidth, child: Center(child: leading)),
            SizedBox(width: 30.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: _highlightedSpans(
                          title, titleStyle ?? AppTextStyles.bodyRegular15),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: AppTextStyles.bodyRegular13
                          .copyWith(color: subtitleColor ?? Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _historyRow(MapSearchHistoryEntry entry) {
    final result = entry.result;
    return _row(
      leading: Icon(Icons.history, size: 60.sp, color: Colors.grey[600]),
      title: entry.title,
      subtitle: result is Restaurant ? result.city : null,
      trailing: IconButton(
        tooltip: context.l10n.mapHistoryRemove,
        icon: Icon(Icons.close, size: 48.sp, color: Colors.grey[500]),
        onPressed: () async {
          await MapSearchHistory.remove(entry);
          _loadHistory();
        },
      ),
      onTap: () => _choose(result),
    );
  }

  Widget _buildHistory() {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(60.w, 18.h, 36.w, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(context.l10n.mapHistory,
                    style: AppTextStyles.bodyBold15),
              ),
              TextButton(
                onPressed: () async {
                  await MapSearchHistory.clear();
                  _loadHistory();
                },
                child: Text(context.l10n.mapHistoryClear,
                    style: AppTextStyles.bodyMedium13
                        .copyWith(color: Colors.grey[600])),
              ),
            ],
          ),
        ),
        for (final entry in _history) _historyRow(entry),
      ],
    );
  }

  Widget _restaurantRow(Restaurant restaurant) {
    final closed = restaurant.isPermanentlyClosed;
    return _row(
      leading:
          RestaurantPin(restaurant: restaurant, size: _pinSize, shadow: false),
      title: restaurant.name,
      titleStyle: closed
          ? AppTextStyles.bodyRegular15.copyWith(
              color: Colors.grey[500],
              decoration: TextDecoration.lineThrough,
              decorationColor: kSemanticError,
            )
          : null,
      subtitle: [
        if (closed) context.l10n.placeClosedForGood,
        if (restaurant.city != null) restaurant.city!,
      ].join(' · ').ifNotEmpty,
      subtitleColor: closed ? kSemanticError : null,
      onTap: () => _choose(restaurant),
    );
  }

  Widget _placeRow(PlaceResult place) {
    return _row(
      leading: Icon(Icons.place_outlined, size: 60.sp, color: Colors.grey[600]),
      title: place.displayName,
      onTap: () => _choose(place),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasResults = _restaurants.isNotEmpty || _places.isNotEmpty;
    final noResults = !hasResults &&
        !_isSearching &&
        _controller.text.trim().length >= _minLength;

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(context.l10n.mapSearchTitle, style: AppTextStyles.baloo22),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: kTextPrimary,
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(AppSpacing.pageHorizontal, 12.h,
                    AppSpacing.pageHorizontal, 12.h),
                child: SearchField(
                  controller: _controller,
                  hintText: widget.includeRestaurants
                      ? context.l10n.mapSearchPlace
                      : context.l10n.mapSearchAddressHint,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onChanged,
                  onSubmitted: _search,
                  trailing: _isSearching
                      ? Padding(
                          padding: EdgeInsets.all(42.w),
                          child: SizedBox(
                            width: 40.sp,
                            height: 40.sp,
                            child:
                                const CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
              ),
              Expanded(
                child: _controller.text.trim().isEmpty && _history.isNotEmpty
                    ? _buildHistory()
                    : noResults
                        ? Padding(
                            padding: EdgeInsets.only(top: 60.h),
                            child: Text(
                              context.l10n.searchNoResult,
                              style: AppTextStyles.bodyRegular15
                                  .copyWith(color: Colors.grey[600]),
                            ),
                          )
                        : ListView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(
                                bottom: MediaQuery.of(context).padding.bottom),
                            children: [
                              for (final restaurant in _restaurants)
                                _restaurantRow(restaurant),
                              for (final place in _places) _placeRow(place),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String? get ifNotEmpty => isEmpty ? null : this;
}
