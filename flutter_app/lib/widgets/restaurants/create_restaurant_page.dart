import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:math' show min;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:latlong2/latlong.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:intl/intl.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../../models/restaurants/restaurant.dart';
import '../../services/auth_service.dart';
import '../../services/geocoding_service.dart';
import '../../services/restaurant_api_service.dart';
import '../../themes/app_colors.dart';
import '../../themes/app_shapes.dart';
import '../../themes/app_spacing.dart';
import '../../themes/app_text_styles.dart';
import '../shared/app_background.dart';
import '../shared/app_button.dart';
import '../shared/app_dialog.dart';
import '../shared/animated_reveal.dart';
import '../shared/app_text_field.dart';
import '../shared/form_error_banner.dart';
import '../shared/form_section.dart';
import '../shared/info_box.dart';
import '../shared/photo_tile.dart';
import '../shared/picked_photos_row.dart';
import '../shared/selectable_chip.dart';
import '../../helpers/osm_place_info.dart';
import '../../helpers/restaurant_drafts.dart';
import 'opening_hours_editor.dart';
import 'pin_picker_page.dart';
import 'restaurant_detail_page.dart';
import 'restaurant_drafts_list.dart';
import 'restaurant_labels.dart';
import 'restaurant_pin.dart';
import 'stop_editor_page.dart';
import '../auth/terms_sheet.dart';
import '../shared/tap_area.dart';

// noHotDrinks is sent as serves_hot_drinks false, without surcharge
enum _MilkPrice { unknown, noHotDrinks, same, plantCostsMore, cowCostsMore }

/// Full-screen form to submit a restaurant. Its position comes from the
/// address (suggestions while typing), or from a pin placed on the map.
///
/// Pops `true` once the restaurant is created (even if some photos failed
/// to upload and the user gave up retrying). When the user finds it was
/// already referenced, pops its position ([LatLng]) for the map to show it.
///
/// With [CreateRestaurantPage.suggest], the same form prefilled with a
/// validated restaurant proposes a change of it instead: only the changed
/// fields are sent, with outdated photos to remove. Pops `true` once sent.
///
/// With [CreateRestaurantPage.edit], the creator changes their pending
/// restaurant directly: the changed fields are saved, their photos removed
/// or added right away. Pops `true` once saved.
class CreateRestaurantPage extends StatefulWidget {
  /// Where the pin picker starts when there is no position yet.
  final LatLng mapCenter;

  /// The restaurant to change, null to create one.
  final Restaurant? original;

  /// [original] is the user's pending restaurant, changed directly rather
  /// than through a suggestion.
  final bool editsDirectly;

  /// A creation left unfinished, to go on with.
  final RestaurantDraft? draft;

  /// Opens on the accessibility section (from the restaurant page's
  /// accessibility sheet).
  final bool scrollToAccessibility;

  const CreateRestaurantPage({super.key, required this.mapCenter, this.draft})
      : original = null,
        editsDirectly = false,
        scrollToAccessibility = false;

  CreateRestaurantPage.suggest(
      {super.key,
      required Restaurant restaurant,
      this.scrollToAccessibility = false})
      : original = restaurant,
        editsDirectly = false,
        draft = null,
        mapCenter = LatLng(restaurant.latitude, restaurant.longitude);

  CreateRestaurantPage.edit(
      {super.key,
      required Restaurant restaurant,
      this.scrollToAccessibility = false})
      : original = restaurant,
        editsDirectly = true,
        draft = null,
        mapCenter = LatLng(restaurant.latitude, restaurant.longitude);

  /// Opens the creation form, first offering to go on with a saved draft
  /// if there are any. Completes with what the form popped: `true` once
  /// sent, the [LatLng] of a place already referenced there, null when
  /// left.
  static Future<Object?> open(BuildContext context,
      {required LatLng mapCenter}) async {
    RestaurantDraft? draft;
    final drafts = await RestaurantDrafts.all();
    if (!context.mounted) return null;
    if (drafts.isNotEmpty) {
      final choice = await showRestaurantDraftPicker(context, drafts);
      if (choice == null || !context.mounted) return null;
      draft = choice.draft;
    }
    return Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) =>
            CreateRestaurantPage(mapCenter: mapCenter, draft: draft),
      ),
    );
  }

  @override
  State<CreateRestaurantPage> createState() => _CreateRestaurantPageState();
}

class _CreateRestaurantPageState extends State<CreateRestaurantPage>
    with WidgetsBindingObserver {
  // Of each kind, so that one submission stays reasonable
  static const int _maxPhotosPerUpload = 10;

  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _accessibilityKey = GlobalKey();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController();
  final _description = TextEditingController();
  final _veganOptions = TextEditingController();
  final _serviceArea = TextEditingController();
  final _hoursNote = TextEditingController();
  final _surcharge = TextEditingController();
  final _phone = TextEditingController();
  final _website = TextEditingController();
  final _facebook = TextEditingController();
  final _instagram = TextEditingController();
  final _menuUrl = TextEditingController();
  final _accessibilityNote = TextEditingController();
  final _comment = TextEditingController();

  final Set<String> _tags = {};
  final Set<String> _serviceOptions = {};
  String? _veganStatus;
  bool _hasStorefront = true;
  bool _hasGlutenFreeOptions = false;

  /// Accessibility (PMR), null when unknown.
  String? _entranceAccess;
  bool? _hasToilets;
  bool? _hasAccessibleToilets;
  List<OpeningSlot> _hours = [];
  bool _hoursUnknown = false;

  /// A food truck changing place with the days: its [_stops] replace the
  /// address and the hours.
  bool _hasStops = false;
  List<RestaurantStop> _stops = [];
  _MilkPrice _milkPrice = _MilkPrice.unknown;
  List<File> _menuPhotos = [];
  List<File> _placePhotos = [];

  /// Main photo of the place, chosen among [_placePhotos]: the first one
  /// unless the user picked another.
  File? _chosenMainPhoto;
  File? get _mainPhoto => _placePhotos.contains(_chosenMainPhoto)
      ? _chosenMainPhoto
      : _placePhotos.firstOrNull;

  bool _isSubmitting = false;
  String? _progress;
  String? _error;

  // Position: from a picked address suggestion, or from the pin picker
  LatLng? _position;
  bool _positionFromPin = false;

  /// Address text the [_position] was found for: once the address is
  /// edited, it's geocoded again on submit (unless the pin was placed).
  String? _geocodedAddress;
  List<PlaceResult> _suggestions = [];

  /// What was prefilled from the OpenStreetMap place picked, to tell the
  /// user to check it.
  String? _osmNotice;

  /// Position already checked for restaurants referenced there (creation
  /// only), so sending doesn't ask again.
  LatLng? _nearbyPosition;
  int _nearbyRequestId = 0;
  Timer? _debounce;

  /// Set while fields are filled from a geocoding result, so it doesn't
  /// trigger a new address search.
  bool _fillingFields = false;

  // Suggestion and edit modes: the form as prefilled, to send only what
  // changed. An edit follows the creation rules, as the restaurant is still
  // being created.
  bool get _hasOriginal => widget.original != null;
  bool get _isSuggestion => _hasOriginal && !widget.editsDirectly;
  bool get _isEdit => _hasOriginal && widget.editsDirectly;
  Map<String, dynamic> _originalPayload = {};
  bool _positionChanged = false;
  final Set<int> _photosToRemove = {};

  /// Photo proposed to show first instead of the current one. A pending
  /// restaurant's photos are pending too, hence [RestaurantPhoto.isFeatured]
  /// rather than its approved [Restaurant.featuredPhoto].
  int? _proposedFeaturedId;
  int? get _currentFeaturedId =>
      widget.original?.featuredPhoto?.id ??
      widget.original?.photos.where((p) => p.isFeatured).firstOrNull?.id;
  int? get _featuredId => _proposedFeaturedId ?? _currentFeaturedId;

  /// The draft this creation is saved to, once saved (or opened from one).
  late String? _draftId = widget.draft?.id;

  /// The form as opened, to tell whether leaving loses anything.
  String _savedSnapshot = '';

  /// The form as last saved in the background, not to save it twice.
  String? _autosavedSnapshot;

  /// The draft was created by a background save only: leaving without
  /// saving removes it.
  bool _draftFromAutosave = false;

  /// A caterer and nothing else: the only kind of place that may have no
  /// storefront (a restaurant or a shop that also caters has one).
  bool get _isCaterer =>
      _tags.length == 1 && _tags.contains(RestaurantTags.caterer);

  /// A grocery and nothing else: no menu to show (link or photos), as
  /// [Restaurant.hasNoMenu].
  bool get _hasNoMenu =>
      _tags.length == 1 && _tags.contains(RestaurantTags.grocery);

  /// No cow milk in a fully vegan place: the surcharge question is moot.
  bool get _asksMilkPrice => _veganStatus != VeganStatus.fullyVegan;
  bool get _withStorefront => !_isCaterer || _hasStorefront;
  bool get _isFoodTruck => _tags.contains(RestaurantTags.foodTruck);
  bool get _withStops => _isFoodTruck && _hasStops && _withStorefront;

  /// Always for a creation; for a suggestion, only without storefront (the
  /// way to order), not to block one on a restaurant that has none.
  bool get _contactRequired => !_isSuggestion || !_withStorefront;

  /// For a creation, unless the stops carry them or it's a caterer (on
  /// order, often without set hours). A suggestion may leave them unknown,
  /// as the restaurant may have none.
  bool get _hoursRequired => !_isSuggestion && !_withStops && !_isCaterer;

  /// As many as the API takes.
  static const int _maxStops = 14;

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    if (original != null) _prefill(original);
    final draft = widget.draft;
    if (draft != null) _restoreDraft(draft);
    _savedSnapshot = _snapshot();
    _address.addListener(_onAddressChanged);
    WidgetsBinding.instance.addObserver(this);
    if (widget.scrollToAccessibility) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scrollToAccessibility());
    }
  }

  /// The list builds its children lazily: scrolls down a screen at a time
  /// until the section exists, then brings it to the top.
  Future<void> _scrollToAccessibility() async {
    while (mounted &&
        _accessibilityKey.currentContext == null &&
        _scroll.hasClients &&
        _scroll.offset < _scroll.position.maxScrollExtent) {
      _scroll.jumpTo(min(_scroll.offset + _scroll.position.viewportDimension,
          _scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    final section = _accessibilityKey.currentContext;
    if (section == null || !section.mounted) return;
    await Scrollable.ensureVisible(section,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.05);
  }

  /// The app may be closed for good once in the background: a creation in
  /// progress is saved as a draft then.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _autosave();
    }
  }

  Future<void> _autosave() async {
    if (_hasOriginal || !_hasUnsavedChanges) return;
    final snapshot = _snapshot();
    if (snapshot == _autosavedSnapshot) return;
    _autosavedSnapshot = snapshot;
    final isNew = _draftId == null;
    await _saveDraft();
    if (isNew) _draftFromAutosave = true;
  }

  // ── Drafts and leaving ───────────────────────────────────────────────────

  /// The form's state, for a draft.
  Map<String, dynamic> _draftFields() => {
        'name': _name.text,
        'address': _address.text,
        'city': _city.text,
        'country': _country.text,
        'description': _description.text,
        'vegan_options': _veganOptions.text,
        'service_area': _serviceArea.text,
        'hours_note': _hoursNote.text,
        'surcharge': _surcharge.text,
        'phone': _phone.text,
        'website': _website.text,
        'facebook': _facebook.text,
        'instagram': _instagram.text,
        'menu_url': _menuUrl.text,
        'accessibility_note': _accessibilityNote.text,
        'tags': _tags.toList(),
        'service_options': _serviceOptions.toList(),
        'vegan_status': _veganStatus,
        'has_storefront': _hasStorefront,
        'gluten_free': _hasGlutenFreeOptions,
        'entrance_access': _entranceAccess,
        'has_toilets': _hasToilets,
        'has_accessible_toilets': _hasAccessibleToilets,
        'hours': _hours.map((s) => s.toJson()).toList(),
        'hours_unknown': _hoursUnknown,
        'has_stops': _hasStops,
        'stops': _stops.map((s) => s.toJson()).toList(),
        'milk_price': _milkPrice.name,
        if (_position != null) ...{
          'latitude': _position!.latitude,
          'longitude': _position!.longitude,
        },
        'position_from_pin': _positionFromPin,
        'geocoded_address': _geocodedAddress,
      };

  void _restoreDraft(RestaurantDraft draft) {
    final f = draft.fields;
    String text(String key) => f[key] as String? ?? '';
    _name.text = text('name');
    _address.text = text('address');
    _city.text = text('city');
    _country.text = text('country');
    _description.text = text('description');
    _veganOptions.text = text('vegan_options');
    _serviceArea.text = text('service_area');
    _hoursNote.text = text('hours_note');
    _surcharge.text = text('surcharge');
    _phone.text = text('phone');
    _website.text = text('website');
    _facebook.text = text('facebook');
    _instagram.text = text('instagram');
    _menuUrl.text = text('menu_url');
    _accessibilityNote.text = text('accessibility_note');
    _tags.addAll((f['tags'] as List?)?.cast<String>() ?? []);
    _serviceOptions
        .addAll((f['service_options'] as List?)?.cast<String>() ?? []);
    _veganStatus = f['vegan_status'] as String?;
    _hasStorefront = f['has_storefront'] as bool? ?? true;
    _hasGlutenFreeOptions = f['gluten_free'] as bool? ?? false;
    _entranceAccess = f['entrance_access'] as String?;
    _hasToilets = f['has_toilets'] as bool?;
    _hasAccessibleToilets = f['has_accessible_toilets'] as bool?;
    _hours = [
      for (final slot in (f['hours'] as List?) ?? [])
        OpeningSlot.fromJson((slot as Map).cast<String, dynamic>()),
    ];
    // hours_unknown left out: a creation can't skip the hours any more
    _hasStops = f['has_stops'] as bool? ?? false;
    _stops = [
      for (final stop in (f['stops'] as List?) ?? [])
        RestaurantStop.fromJson((stop as Map).cast<String, dynamic>()),
    ];
    _milkPrice =
        _MilkPrice.values.asNameMap()[f['milk_price']] ?? _MilkPrice.unknown;
    final lat = (f['latitude'] as num?)?.toDouble();
    final lng = (f['longitude'] as num?)?.toDouble();
    _position = lat != null && lng != null ? LatLng(lat, lng) : null;
    _positionFromPin = f['position_from_pin'] as bool? ?? false;
    _geocodedAddress = f['geocoded_address'] as String?;
    // Photos the system may have removed are left out
    _menuPhotos = [
      for (final path in draft.menuPhotos)
        if (File(path).existsSync()) File(path),
    ];
    _placePhotos = [
      for (final path in draft.placePhotos)
        if (File(path).existsSync()) File(path),
    ];
    _chosenMainPhoto = _placePhotos
        .where((photo) => photo.path == draft.mainPhoto)
        .firstOrNull;
  }

  String _snapshot() => jsonEncode({
        'fields': _draftFields(),
        'menu': _menuPhotos.map((p) => p.path).toList(),
        'place': _placePhotos.map((p) => p.path).toList(),
        'main': _mainPhoto?.path,
      });

  bool get _hasUnsavedChanges =>
      !_isSubmitting && _snapshot() != _savedSnapshot;

  Future<void> _saveDraft() async {
    final draft = await RestaurantDrafts.save(
      id: _draftId,
      fields: _draftFields(),
      menuPhotos: _menuPhotos,
      placePhotos: _placePhotos,
      mainPhoto: _mainPhoto,
    );
    _draftId = draft.id;
  }

  /// Asks before leaving a form with changes: a creation can be kept as a
  /// draft, a suggestion or an edit is just dropped. Dismissed: stays on the
  /// form.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => _hasOriginal
          ? AppDialog(
              image: 'lib/assets/images/characters/cow-mby.webp',
              title: _isEdit
                  ? context.l10n.placeLeaveEdit
                  : context.l10n.placeLeaveSuggestion,
              message: _isEdit
                  ? context.l10n.placeLeaveEditDetail
                  : context.l10n.placeLeaveSuggestionDetail,
              primaryLabel:
                  _isEdit ? context.l10n.placeKeepEditing : context.l10n.placeKeepSuggesting,
              onPrimary: () => Navigator.of(ctx).pop(false),
              secondaryLabel: context.l10n.placeDiscard,
              onSecondary: () => Navigator.of(ctx).pop(true),
            )
          : AppDialog(
              image: 'lib/assets/images/characters/cow-mby.webp',
              title: context.l10n.placeLeaveNew,
              message: context.l10n.placeLeaveNewDetail,
              primaryLabel: context.l10n.placeDraftSave,
              onPrimary: () async {
                await _saveDraft();
                _draftFromAutosave = false;
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              secondaryLabel: context.l10n.placeLeaveNoSave,
              onSecondary: () async {
                // Saved in the background only: not wanted after all
                final draftId = _draftId;
                if (_draftFromAutosave && draftId != null) {
                  await RestaurantDrafts.delete(draftId);
                }
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
            ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  void _prefill(Restaurant r) {
    _name.text = r.name;
    _address.text = r.address ?? '';
    _city.text = r.city ?? '';
    _country.text = r.country ?? '';
    _description.text = r.description ?? '';
    _veganOptions.text = r.veganOptionsDetails ?? '';
    _serviceArea.text = r.serviceArea ?? '';
    _hoursNote.text = r.openingHoursNote ?? '';
    _phone.text = r.phone ?? '';
    _website.text = r.website ?? '';
    _facebook.text = r.facebook ?? '';
    _instagram.text = r.instagram ?? '';
    _menuUrl.text = r.menuUrl ?? '';
    _accessibilityNote.text = r.accessibilityNote ?? '';
    _tags.addAll(r.tags);
    _serviceOptions.addAll(r.serviceOptions);
    _veganStatus = r.veganStatus;
    _hasStorefront = r.hasStorefront;
    _hasGlutenFreeOptions = r.hasGlutenFreeOptions;
    _entranceAccess = r.entranceAccess;
    _hasToilets = r.hasToilets;
    _hasAccessibleToilets = r.hasAccessibleToilets;
    _hours = [...r.openingHours];
    // Only a suggestion offers "unknown hours"; an edit shows the editor
    _hoursUnknown = _isSuggestion && r.openingHours.isEmpty;
    _hasStops = r.stops.isNotEmpty;
    _stops = [...r.stops];
    final surcharge = r.plantMilkSurcharge;
    _milkPrice = switch (surcharge) {
      null when r.servesHotDrinks == false => _MilkPrice.noHotDrinks,
      null => _MilkPrice.unknown,
      0 => _MilkPrice.same,
      > 0 => _MilkPrice.plantCostsMore,
      _ => _MilkPrice.cowCostsMore,
    };
    if (surcharge != null && surcharge != 0) {
      _surcharge.text = NumberFormat('0.00', LanguageService.formatLocale)
          .format(surcharge.abs());
    }
    _position = widget.mapCenter;
    _positionFromPin = true;
    _geocodedAddress = _address.text;
    _originalPayload = _payload(widget.mapCenter);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _scroll.dispose();
    for (final c in [
      _name,
      _address,
      _city,
      _country,
      _description,
      _veganOptions,
      _serviceArea,
      _hoursNote,
      _surcharge,
      _phone,
      _website,
      _facebook,
      _instagram,
      _menuUrl,
      _accessibilityNote,
      _comment,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Address and position ─────────────────────────────────────────────────

  String get _addressQuery => [_address.text.trim(), _city.text.trim()]
      .where((part) => part.isNotEmpty)
      .join(', ');

  /// Suggests matching addresses while the user types (debounced, as the
  /// Nominatim usage policy asks).
  void _onAddressChanged() {
    if (_fillingFields) return;
    _debounce?.cancel();
    if (_address.text.trim().length < 5) {
      if (_suggestions.isNotEmpty) setState(() => _suggestions = []);
      return;
    }
    final query = _addressQuery;
    _debounce = Timer(const Duration(milliseconds: 800), () async {
      final results = await GeocodingService.search(query,
          addressDetails: true, extraTags: true);
      if (mounted && query == _addressQuery) {
        setState(() => _suggestions = results);
      }
    });
  }

  void _fillAddress(PlaceResult place) {
    _fillingFields = true;
    if (place.street != null) _address.text = place.street!;
    if (place.city != null) _city.text = place.city!;
    if (place.country != null) _country.text = place.country!;
    _fillingFields = false;
    _geocodedAddress = _address.text;
  }

  void _selectSuggestion(PlaceResult place) {
    FocusScope.of(context).unfocus();
    setState(() {
      _positionChanged = true;
      _fillAddress(place);
      _position = LatLng(place.latitude, place.longitude);
      _positionFromPin = false;
      _suggestions = [];
      _prefillFromOsm(OsmPlaceInfo.from(place));
    });
    _checkNearby(LatLng(place.latitude, place.longitude));
  }

  /// Warns right away when restaurants are already referenced there,
  /// rather than only when sending.
  Future<void> _checkNearby(LatLng position) async {
    if (_hasOriginal) return;
    final requestId = ++_nearbyRequestId;
    final nearby = await RestaurantApiService.getNearbyRestaurants(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    // A newer address was picked meanwhile
    if (!mounted || requestId != _nearbyRequestId) return;
    // Failed check: the one at sending still runs
    _nearbyPosition = nearby == null ? null : position;
    if (nearby != null && nearby.isNotEmpty) {
      await _askDuplicate(nearby, position);
    }
  }

  /// Fills the fields still empty with what OpenStreetMap knows about the
  /// place picked (never what the user already entered).
  void _prefillFromOsm(OsmPlaceInfo? info) {
    if (info == null) return;
    final filled = <String>[];
    void text(TextEditingController controller, String? value, String label) {
      if (value == null || controller.text.trim().isNotEmpty) return;
      controller.text = value;
      filled.add(label);
    }

    text(_name, info.name, context.l10n.fieldName);
    if (_tags.isEmpty && info.tags.isNotEmpty) {
      _tags.addAll(info.tags);
      filled.add(context.l10n.fieldType);
    }
    if (_veganStatus == null && info.veganStatus != null) {
      _veganStatus = info.veganStatus;
      filled.add(context.l10n.fieldStatus);
    }
    if (!_hasGlutenFreeOptions && info.glutenFree) {
      _hasGlutenFreeOptions = true;
      filled.add(context.l10n.fieldGlutenFree);
    }
    if (_serviceOptions.isEmpty && info.serviceOptions.isNotEmpty) {
      _serviceOptions.addAll(info.serviceOptions);
      filled.add(context.l10n.osmService);
    }
    if (_entranceAccess == null && info.entranceAccess != null) {
      _entranceAccess = info.entranceAccess;
      filled.add(context.l10n.osmEntrance);
    }
    if (_hasToilets == null && info.hasToilets != null) {
      _hasToilets = info.hasToilets;
      filled.add(context.l10n.fieldToilets);
    }
    if (_hasAccessibleToilets == null && info.hasAccessibleToilets != null) {
      _hasAccessibleToilets = info.hasAccessibleToilets;
      filled.add(context.l10n.osmAccessibleToilets);
    }
    final hours = info.openingHours;
    if (_hours.isEmpty && hours != null) {
      _hours = hours;
      _hoursUnknown = false;
      filled.add(context.l10n.fieldHours);
    }
    // Same characters as the phone field accepts
    text(_phone, info.phone?.replaceAll(RegExp(r'[^0-9+ .()-]'), ''),
        context.l10n.fieldPhone);
    text(_website, info.website, context.l10n.fieldSite);
    text(_facebook, info.facebook, 'Facebook');
    text(_instagram, info.instagram, 'Instagram');
    text(_menuUrl, info.menuUrl, context.l10n.fieldMenu);

    _osmNotice = filled.isEmpty
        ? null
        : context.l10n.osmFilled(filled.join(', '));
  }

  /// Places the restaurant with the pin, then fills the address from it.
  Future<void> _pickOnMap() async {
    FocusScope.of(context).unfocus();
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) =>
            PinPickerPage(initialPosition: _position ?? widget.mapCenter),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _position = picked;
      _positionFromPin = true;
      _positionChanged = true;
      _suggestions = [];
    });
    _checkNearby(picked);
    final place =
        await GeocodingService.reverse(picked.latitude, picked.longitude);
    if (place != null && mounted) setState(() => _fillAddress(place));
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  String? _text(TextEditingController c) {
    final value = c.text.trim();
    return value.isEmpty ? null : value;
  }

  /// Checks what the form fields can't, returns the first problem.
  String? _check() {
    if (_tags.isEmpty) return context.l10n.placeNeedType;
    if (_veganStatus == null) return context.l10n.placeNeedStatus;
    if (_withStops && _stops.isEmpty) {
      return context.l10n.placeNeedStop;
    }
    if (_hoursRequired && _hours.isEmpty) {
      return context.l10n.placeNeedHours;
    }
    // Dine-in, hidden and not sent without storefront, doesn't count
    if (!_isSuggestion &&
        _serviceOptions.every((option) =>
            !_withStorefront && option == RestaurantServiceOptions.dineIn)) {
      return context.l10n.placeNeedService;
    }
    if (_contactRequired &&
        [_phone, _website, _facebook, _instagram]
            .every((c) => _text(c) == null)) {
      return _withStorefront
          ? context.l10n.placeNeedContact
          : context.l10n.placeNeedOrder;
    }
    if (_asksMilkPrice &&
        (_milkPrice == _MilkPrice.plantCostsMore ||
            _milkPrice == _MilkPrice.cowCostsMore) &&
        _surchargeAmount() == null) {
      return context.l10n.placeNeedMilk;
    }
    return null;
  }

  /// The text fields [_requiredFilled] reads, to grey the send button while
  /// typing.
  late final Listenable _requiredFields = Listenable.merge([
    _name,
    _address,
    _city,
    _country,
    _description,
    _serviceArea,
    _veganOptions,
    _surcharge,
    _phone,
    _website,
    _facebook,
    _instagram,
  ]);

  /// Whether every required field is filled; formats are checked when
  /// sending.
  bool get _requiredFilled =>
      _text(_name) != null &&
      _text(_country) != null &&
      (_isSuggestion || _text(_description) != null) &&
      // The stops carry the address and city
      (_withStops ||
          (_text(_city) != null &&
              (_withStorefront
                  ? _text(_address) != null
                  : _text(_serviceArea) != null))) &&
      (_veganStatus != VeganStatus.veganOptions ||
          _text(_veganOptions) != null) &&
      _check() == null;

  double? _surchargeAmount() {
    final value = double.tryParse(_surcharge.text.trim().replaceAll(',', '.'));
    if (value == null || value <= 0 || value > 5) return null;
    return value;
  }

  double? get _plantMilkSurcharge => !_asksMilkPrice
      ? null
      : switch (_milkPrice) {
          _MilkPrice.unknown || _MilkPrice.noHotDrinks => null,
          _MilkPrice.same => 0,
          _MilkPrice.plantCostsMore => _surchargeAmount(),
          _MilkPrice.cowCostsMore => -(_surchargeAmount() ?? 0),
        };

  /// Known only when the milk price question was answered (a known price
  /// means hot drinks, as the API assumes).
  bool? get _servesHotDrinks => !_asksMilkPrice
      ? null
      : switch (_milkPrice) {
          _MilkPrice.unknown => null,
          _MilkPrice.noHotDrinks => false,
          _ => true,
        };

  /// The slots of all the stops, in week order.
  List<OpeningSlot> get _stopSlots => [
        for (final stop in _stops) ...stop.openingHours
      ]..sort((a, b) => (a.day * 24 * 60 + a.openMinutes)
          .compareTo(b.day * 24 * 60 + b.openMinutes));

  /// The restaurant as the API expects it, from the form. With stops, the
  /// first one is the position and the hours are all of theirs, as the API
  /// sets them anyway.
  Map<String, dynamic> _payload(LatLng position) {
    final firstStop = _withStops ? _stops.firstOrNull : null;
    final stopSlots = _stopSlots;
    return {
      'name': _name.text.trim(),
      'latitude': firstStop?.latitude ?? position.latitude,
      'longitude': firstStop?.longitude ?? position.longitude,
      'address': firstStop != null ? firstStop.address : _text(_address),
      'city': firstStop != null ? firstStop.city ?? _text(_city) : _text(_city),
      'country': _text(_country),
      'description': _text(_description),
      'vegan_status': _veganStatus,
      'vegan_options_details': _veganStatus == VeganStatus.veganOptions
          ? _text(_veganOptions)
          : null,
      'has_gluten_free_options': _hasGlutenFreeOptions,
      'tags': _tags.toList(),
      // In the usual order; no dine-in without storefront
      'service_options': [
        for (final (value, _) in RestaurantServiceOptions.all)
          if (_serviceOptions.contains(value) &&
              (_withStorefront || value != RestaurantServiceOptions.dineIn))
            value,
      ],
      'plant_milk_surcharge': _plantMilkSurcharge,
      'serves_hot_drinks': _servesHotDrinks,
      'has_storefront': _withStorefront,
      'service_area': _withStorefront ? null : _text(_serviceArea),
      // No place to welcome customers without storefront, nor accessible
      // toilets without toilets (OpenStreetMap may say both)
      'entrance_access': _withStorefront ? _entranceAccess : null,
      'has_toilets': _withStorefront ? _hasToilets : null,
      'has_accessible_toilets': !_withStorefront || _hasToilets == false
          ? null
          : _hasAccessibleToilets,
      'accessibility_note': _withStorefront ? _text(_accessibilityNote) : null,
      'opening_hours': _withStops
          ? stopSlots.isEmpty
              ? null
              : stopSlots.map((s) => s.toJson()).toList()
          : _hoursUnknown || _hours.isEmpty
              ? null
              : _hours.map((s) => s.toJson()).toList(),
      'opening_hours_note': _text(_hoursNote),
      'stops': _withStops ? _stops.map((s) => s.toJson()).toList() : null,
      'phone': _text(_phone),
      'website': _text(_website),
      'facebook': _text(_facebook),
      'instagram': _text(_instagram),
      'menu_url': _hasNoMenu ? null : _text(_menuUrl),
    };
  }

  /// The fields that differ from the prefilled form (suggestion or edit).
  Map<String, dynamic> _changes() {
    // The pin only moves when the user picked a new address or placed it
    final position =
        _positionChanged && _position != null ? _position! : widget.mapCenter;
    final payload = _payload(position);
    return {
      for (final entry in payload.entries)
        if (jsonEncode(entry.value) != jsonEncode(_originalPayload[entry.key]))
          entry.key: entry.value,
    };
  }

  bool get _featuredChanged =>
      _proposedFeaturedId != null && _proposedFeaturedId != _currentFeaturedId;

  /// The new photos to upload, menu ones first.
  List<(String, File)> get _newPhotos => [
        if (!_hasNoMenu)
          for (final photo in _menuPhotos) (RestaurantPhoto.kindMenu, photo),
        for (final photo in _placePhotos) (RestaurantPhoto.kindPlace, photo),
      ];

  /// Sends the fields that differ from the prefilled form, and the photos
  /// to remove, as a suggestion.
  Future<void> _submitSuggestion() async {
    final original = widget.original!;
    final changes = _changes();
    final featuredChanged = _featuredChanged;
    if (changes.isEmpty && _photosToRemove.isEmpty && !featuredChanged) {
      setState(() => _error = context.l10n.placeNothingChanged);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
      _progress = context.l10n.placeSendingSuggestion;
      _suggestions = [];
    });
    final result = await RestaurantApiService.createSuggestion(
      restaurantId: original.id,
      changes: changes,
      removePhotoIds: _photosToRemove.toList(),
      featuredPhotoId: featuredChanged ? _proposedFeaturedId : null,
      comment: _text(_comment),
    );
    if (!mounted) return;
    if (result.ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _progress = null;
      _error = result.error ??
          context.l10n.commonSendFailed;
    });
  }

  /// Saves the fields of the user's pending restaurant that differ from the
  /// prefilled form, then removes the photos marked, shows the chosen one
  /// first and uploads the new ones.
  Future<void> _submitEdit() async {
    final original = widget.original!;
    final changes = _changes();
    final featuredChanged = _featuredChanged;
    final newPhotos = _newPhotos;
    if (changes.isEmpty &&
        _photosToRemove.isEmpty &&
        !featuredChanged &&
        newPhotos.isEmpty) {
      setState(() => _error = context.l10n.placeNothingChanged);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
      _progress = context.l10n.commonSaving;
      _suggestions = [];
    });
    if (changes.isNotEmpty) {
      final result =
          await RestaurantApiService.updateRestaurant(original.id, changes);
      if (!mounted) return;
      if (result.restaurant == null) {
        setState(() {
          _isSubmitting = false;
          _progress = null;
          _error = result.error ??
              context.l10n.commonSaveFailed;
        });
        return;
      }
    }
    // Best effort from here on: the fields are saved
    for (final photoId in _photosToRemove) {
      await RestaurantApiService.deleteRestaurantPhoto(
          restaurantId: original.id, photoId: photoId);
    }
    if (featuredChanged) {
      await RestaurantApiService.featureRestaurantPhoto(
          restaurantId: original.id, photoId: _proposedFeaturedId!);
    }
    await _uploadPhotos(original.id, newPhotos,
        mainPhoto: _keptPhotos.isEmpty ? _mainPhoto : null);
  }

  /// The restaurant's position, null when it can't be found. Without
  /// storefront the pin goes to the city center, never to the caterer's own
  /// address.
  Future<LatLng?> _resolvePosition() async {
    final firstStop = _withStops ? _stops.firstOrNull : null;
    if (firstStop != null) {
      return LatLng(firstStop.latitude, firstStop.longitude);
    }
    if (!_withStorefront) {
      final query =
          [_text(_city), _text(_country)].whereType<String>().join(', ');
      final places = await GeocodingService.search(query);
      return places.isEmpty
          ? null
          : LatLng(places.first.latitude, places.first.longitude);
    }
    final position = _position;
    if (position != null &&
        (_positionFromPin || _address.text == _geocodedAddress)) {
      return position;
    }
    final query = [_text(_address), _text(_city), _text(_country)]
        .whereType<String>()
        .join(', ');
    final places = await GeocodingService.search(query);
    return places.isEmpty
        ? null
        : LatLng(places.first.latitude, places.first.longitude);
  }

  /// Restaurants already referenced right there, checked when sending:
  /// true to go on creating.
  Future<bool> _confirmNoDuplicate(LatLng position) async {
    final nearby = await RestaurantApiService.getNearbyRestaurants(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    if (nearby == null || nearby.isEmpty || !mounted) return true;
    return _askDuplicate(nearby, position);
  }

  /// Shows the restaurants already referenced there; each opens over the
  /// form (kept as is when coming back). True to go on creating; "it's the
  /// same place" closes the form, popping [position] for the map to show
  /// it. Dismissed counts as no (when sending).
  Future<bool> _askDuplicate(List<Restaurant> nearby, LatLng position) async {
    final goOn = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        image: 'lib/assets/images/characters/cow-mby.webp',
        title: context.l10n.placeSameTitle,
        message: nearby.length > 1
            ? context.l10n.placeSameSeveral
            : context.l10n.placeSameOne,
        content: Column(
          children: [
            for (final restaurant in nearby.take(5))
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: TapArea.ink(
                  onTap: () => RestaurantDetailPage.open(ctx, restaurant),
                  customBorder: squircleBorder(radius: 30.r),
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 30.w, vertical: 24.h),
                    decoration: ShapeDecoration(
                      shape: squircleBorder(
                        radius: 30.r,
                        side: const BorderSide(color: kBorderDefault),
                      ),
                    ),
                    child: Row(
                      children: [
                        RestaurantPin(
                            restaurant: restaurant, size: 28, shadow: false),
                        SizedBox(width: 24.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(restaurant.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyBold15),
                              if (!restaurant.validated)
                                Text(context.l10n.placePending,
                                    style: AppTextStyles.bodyRegular13
                                        .copyWith(color: kAccentYellow)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.grey[500]),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        primaryLabel: context.l10n.placeSameYes,
        primaryColor: kAccentYellow,
        onPrimary: () => Navigator.of(ctx).pop(false),
        secondaryLabel: context.l10n.placeSameNo,
        secondaryColor: kSemanticSuccess,
        onSecondary: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (goOn == false && mounted) {
      Navigator.of(context).pop(position);
      return false;
    }
    return goOn == true;
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    final problem = _check();
    if (form == null || !form.validate() || problem != null) {
      setState(() => _error = problem ?? context.l10n.placeCheckFields);
      return;
    }
    if (!await TermsGate.ensureAccepted(context) || !mounted) return;
    if (_isSuggestion) return _submitSuggestion();
    if (_isEdit) return _submitEdit();

    setState(() {
      _isSubmitting = true;
      _error = null;
      _progress = context.l10n.placeLocating;
      _suggestions = [];
    });

    final position = await _resolvePosition();
    if (!mounted) return;
    if (position == null) {
      setState(() {
        _isSubmitting = false;
        _progress = null;
        _error = _withStorefront
            ? context.l10n.placeNoAddress
            : context.l10n.placeNoCity;
      });
      return;
    }
    // Asked again only when not already shown for this very position
    if (position != _nearbyPosition && !await _confirmNoDuplicate(position)) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _progress = null;
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _progress = context.l10n.placeSending);

    final result =
        await RestaurantApiService.createRestaurant(_payload(position));
    if (!mounted) return;

    final restaurant = result.restaurant;
    if (restaurant == null) {
      setState(() {
        _isSubmitting = false;
        _progress = null;
        _error = result.error ??
            context.l10n.commonSendFailed;
      });
      return;
    }

    await _uploadPhotos(restaurant.id, _newPhotos, mainPhoto: _mainPhoto);
  }

  /// Uploads the photos one by one, then makes [mainPhoto] the one shown
  /// first; on failure, offers to retry the failed ones. The restaurant
  /// exists either way, so the page then closes.
  Future<void> _uploadPhotos(int restaurantId, List<(String, File)> photos,
      {File? mainPhoto}) async {
    final failed = <(String, File)>[];
    final reasons = <String>{};
    int? mainPhotoId;
    for (var i = 0; i < photos.length; i++) {
      if (mounted) {
        setState(
            () => _progress = context.l10n.placeSendingPhotos(i + 1, photos.length));
      }
      final (kind, file) = photos[i];
      final result = await RestaurantApiService.uploadRestaurantPhoto(
        restaurantId: restaurantId,
        kind: kind,
        photo: file,
      );
      if (!result.ok) {
        failed.add(photos[i]);
        if (result.error != null) reasons.add(result.error!);
      } else if (file == mainPhoto) {
        mainPhotoId = result.photoId;
      }
    }
    // Best effort: by default the first place photo is the main one anyway
    if (mainPhotoId != null) {
      await RestaurantApiService.featureRestaurantPhoto(
          restaurantId: restaurantId, photoId: mainPhotoId);
    }
    if (!mounted) return;

    if (failed.isNotEmpty) {
      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AppDialog(
          image: 'lib/assets/images/characters/cow-not.webp',
          title: context.l10n.placePhotosFailedTitle,
          message: context.l10n.placePhotosFailed(failed.length),
          content: reasons.isEmpty
              ? null
              : InfoBox(
                  text: reasons.join('\n'),
                  symbol: '!',
                  color: kSemanticError,
                  backgroundColor: kSemanticError.withValues(alpha: 0.08),
                ),
          primaryLabel: context.l10n.commonRetry,
          onPrimary: () => Navigator.of(ctx).pop(true),
          secondaryLabel: context.l10n.placeWithoutPhotos,
          onSecondary: () => Navigator.of(ctx).pop(false),
        ),
      );
      if (retry == true && mounted) {
        return _uploadPhotos(restaurantId, failed, mainPhoto: mainPhoto);
      }
    }
    // Created: the draft it came from is done
    final draftId = _draftId;
    if (draftId != null) await RestaurantDrafts.delete(draftId);
    if (mounted) Navigator.of(context).pop(true);
  }

  // ── Build helpers ─────────────────────────────────────────────────────────

  Widget _section(String title, List<Widget> children,
          {String? subtitle, bool isRequired = false}) =>
      FormSection(
        title: title,
        subtitle: subtitle,
        isRequired: isRequired,
        children: children,
      );

  /// Locked while sending.
  Widget _choiceChip(String label, bool selected, VoidCallback onTap,
          {IconData? icon, Color? iconColor, Color? selectedColor}) =>
      SelectableChip(
        label: label,
        selected: selected,
        onTap: _isSubmitting ? null : onTap,
        icon: icon,
        iconColor: iconColor,
        selectedColor: selectedColor,
      );

  /// Accessibility answers in the colors of the restaurant page's sheet:
  /// green when accessible, orange with help, red when not, grey unknown.
  static Color _accessColor(Object? answer) => switch (answer) {
        null => Colors.grey[600]!,
        true || EntranceAccess.stepFree => kSemanticSuccess,
        EntranceAccess.rampOnRequest => kVeganOptionsOrange,
        _ => kSemanticError,
      };

  Widget _gap() => SizedBox(height: 24.h);

  /// A question of the accessibility section, above its chips.
  Widget _questionLabel(String label) => Padding(
        padding: EdgeInsets.only(bottom: 18.h),
        child: Text(label, style: AppTextStyles.bodyMedium15),
      );

  /// "Je ne sais pas" (null), "Oui", "Non" chips.
  Widget _yesNoChips(bool? value, ValueChanged<bool?> onChanged) => Wrap(
        spacing: 18.w,
        runSpacing: 18.h,
        children: [
          for (final (choice, label) in [
            (null, context.l10n.commonDontKnow),
            (true, context.l10n.commonYes),
            (false, context.l10n.commonNo),
          ])
            _choiceChip(
                label, value == choice, () => setState(() => onChanged(choice)),
                selectedColor: _accessColor(choice)),
        ],
      );

  /// Place and menu photos the user may remove: the approved ones for a
  /// suggestion (the API only removes those), their own for an edit (the
  /// API only lets them delete those).
  List<RestaurantPhoto> get _removablePhotos {
    final userId = AuthService.currentUser?.id;
    return [
      for (final photo in widget.original?.photos ?? <RestaurantPhoto>[])
        if (photo.reviewId == null &&
            (_isEdit ? photo.userId == userId : !photo.isPending))
          photo,
    ];
  }

  /// The [_removablePhotos] not marked to remove.
  List<RestaurantPhoto> get _keptPhotos => [
        for (final photo in _removablePhotos)
          if (!_photosToRemove.contains(photo.id)) photo,
      ];

  /// Tapping a photo marks it to remove (tap again to keep it); the removal
  /// is sent with the suggestion and applied once validated, or done when
  /// an edit is saved.
  Widget _buildRemovablePhotos() {
    final size = 220.w;
    final count = _photosToRemove.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 24.w,
          runSpacing: 24.w,
          children: [
            for (final (index, photo) in _removablePhotos.indexed)
              Builder(builder: (context) {
                final marked = _photosToRemove.contains(photo.id);
                return PhotoTile(
                  image: CachedNetworkImageProvider(photo.url),
                  size: size,
                  semanticLabel: context.l10n.photoNumber(index + 1),
                  outline: marked ? kSemanticError : null,
                  opacity: marked ? 0.4 : 1,
                  onTap: _isSubmitting
                      ? null
                      : () => setState(() {
                            if (marked) {
                              _photosToRemove.remove(photo.id);
                            } else {
                              _photosToRemove.add(photo.id);
                              // A removed photo can't be shown first
                              if (_proposedFeaturedId == photo.id) {
                                _proposedFeaturedId = null;
                              }
                            }
                          }),
                  overlays: [
                    if (marked)
                      Positioned.fill(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_outline,
                                size: 72.sp, color: kSemanticError),
                            Text(context.l10n.photoToRemove,
                                style: AppTextStyles.bodyBold13
                                    .copyWith(color: kSemanticError)),
                          ],
                        ),
                      ),
                  ],
                );
              }),
          ],
        ),
        if (count > 0) ...[
          SizedBox(height: 18.h),
          Text(
            _isEdit
                ? context.l10n.placePhotosDelete(count)
                : context.l10n.placePhotosRemove(count),
            style: AppTextStyles.bodyRegular13.copyWith(color: kSemanticError),
          ),
        ],
      ],
    );
  }

  /// The [_keptPhotos] to choose the one shown first among; tapping one
  /// picks it.
  Widget _buildFeaturedPicker() {
    final size = 220.w;
    return Wrap(
      spacing: 24.w,
      runSpacing: 24.w,
      children: [
        for (final (index, photo) in _keptPhotos.indexed)
          PhotoTile(
            image: CachedNetworkImageProvider(photo.url),
            size: size,
            featured: photo.id == _featuredId,
            semanticLabel: context.l10n.photoNumber(index + 1),
            onTap: _isSubmitting
                ? null
                : () => setState(() => _proposedFeaturedId = photo.id),
          ),
      ],
    );
  }

  Widget _buildSuggestions() {
    return Container(
      margin: EdgeInsets.only(top: 12.h),
      decoration: ShapeDecoration(
        color: Colors.white,
        shape: squircleBorder(
          radius: 36.r,
          side: const BorderSide(color: kBorderDefault),
        ),
      ),
      child: Column(
        children: [
          for (final place in _suggestions)
            Builder(builder: (context) {
              // A place (restaurant, café...) rather than an address
              final isPlace =
                  OsmPlaceInfo.from(place) != null && place.name != null;
              return ListTile(
                dense: true,
                leading: Icon(
                    isPlace ? Icons.storefront : Icons.location_on_outlined,
                    color: Theme.of(context).colorScheme.primary),
                title: isPlace
                    ? Text(place.name!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyBold13)
                    : Text(place.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyRegular13),
                subtitle: isPlace
                    ? Text(place.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyRegular13
                            .copyWith(color: Colors.grey[600]))
                    : null,
                onTap: () => _selectSuggestion(place),
              );
            }),
        ],
      ),
    );
  }

  /// Where the restaurant will be: found from the address, or placed with
  /// the pin, which stays possible either way.
  Widget _buildPositionRow() {
    final primary = Theme.of(context).colorScheme.primary;
    final hasPosition = _position != null;
    final label = !hasPosition
        ? context.l10n.pinFromAddress
        : _positionFromPin
            ? context.l10n.pinPlaced
            : context.l10n.pinFound;
    return Row(
      children: [
        Icon(
          hasPosition ? Icons.location_on : Icons.location_searching,
          size: 52.sp,
          color: hasPosition ? primary : Colors.grey[500],
        ),
        SizedBox(width: 18.w),
        Expanded(
          child: Text(label,
              style: AppTextStyles.bodyRegular13
                  .copyWith(color: Colors.grey[700])),
        ),
        TextButton.icon(
          onPressed: _isSubmitting ? null : _pickOnMap,
          icon: const Icon(Icons.map_outlined),
          label: Text(hasPosition ? context.l10n.pinAdjust : context.l10n.pinPlace),
        ),
      ],
    );
  }

  /// Adds a stop, or changes the one at [index].
  Future<void> _editStop([int? index]) async {
    FocusScope.of(context).unfocus();
    final last = _stops.lastOrNull;
    final stop = await Navigator.of(context).push<RestaurantStop>(
      MaterialPageRoute(
        builder: (_) => StopEditorPage(
          stop: index == null ? null : _stops[index],
          otherSlots: [
            for (final (i, other) in _stops.indexed)
              if (i != index) ...other.openingHours,
          ],
          mapCenter: last != null
              ? LatLng(last.latitude, last.longitude)
              : _position ?? widget.mapCenter,
        ),
      ),
    );
    if (stop == null || !mounted) return;
    setState(() => _stops = index == null
        ? [..._stops, stop]
        : [for (final (i, s) in _stops.indexed) i == index ? stop : s]);
    // The first stop is the truck's position, checked as an address would be
    if (index == null && _stops.length == 1) {
      _checkNearby(LatLng(stop.latitude, stop.longitude));
    }
  }

  Widget _buildStopCard(int index) {
    final stop = _stops[index];
    final where = [stop.address, stop.city]
        .whereType<String>()
        .where((part) => part != stop.title)
        .join(', ');
    return Padding(
      padding: EdgeInsets.only(bottom: 18.h),
      child: TapArea.ink(
        onTap: _isSubmitting ? null : () => _editStop(index),
        customBorder: squircleBorder(radius: 30.r),
        child: Container(
          padding: EdgeInsets.fromLTRB(30.w, 24.h, 6.w, 24.h),
          decoration: ShapeDecoration(
            color: Colors.white,
            shape: squircleBorder(
              radius: 30.r,
              side: const BorderSide(color: kBorderDefault),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.location_on,
                  size: 52.sp, color: Theme.of(context).colorScheme.primary),
              SizedBox(width: 18.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stop.title, style: AppTextStyles.bodyBold15),
                    if (where.isNotEmpty)
                      Text(where,
                          style: AppTextStyles.bodyRegular13
                              .copyWith(color: Colors.grey[600])),
                    Text(
                        [stop.daysLabel ?? context.l10n.stopVaries, stop.note]
                            .whereType<String>()
                            .join(' · '),
                        style: AppTextStyles.bodyRegular13
                            .copyWith(color: Colors.grey[700])),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.stopRemove,
                onPressed: _isSubmitting
                    ? null
                    : () =>
                        setState(() => _stops = [..._stops]..removeAt(index)),
                icon: Icon(Icons.delete_outline, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Same rule as the API: 6 to 20 digits, optional leading "+".
  String? _phoneValidator(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return null;
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (digits < 6 || digits > 20 || phone.lastIndexOf('+') > 0) {
      return context.l10n.formPhoneInvalid;
    }
    return null;
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? context.l10n.formRequired : null;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    // Typing doesn't rebuild the page, so whether something would be lost
    // is checked when leaving, not through canPop
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Not to get the focus back when the dialog closes, the keyboard
        // then reopening as the page leaves
        FocusScope.of(context).unfocus();
        if (_hasUnsavedChanges) {
          _confirmLeave();
        } else {
          Navigator.of(context).pop();
        }
      },
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(
                _isEdit
                    ? context.l10n.placeEdit
                    : _isSuggestion
                        ? context.l10n.placeSuggest
                        : context.l10n.placeAdd,
                style: AppTextStyles.baloo22
                    .copyWith(fontWeight: const FontWeight(500))),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: kTextPrimary,
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      controller: _scroll,
                      padding: EdgeInsets.fromLTRB(AppSpacing.pageHorizontal, 0,
                          AppSpacing.pageHorizontal, 48.h),
                      children: [
                        SizedBox(height: 12.h),
                        InfoBox(
                          text: _isEdit
                              ? context.l10n.placeEditIntro
                              : _isSuggestion
                                  ? context.l10n.placeSuggestIntro
                                  : context.l10n.placeAddIntro,
                          symbol: _hasOriginal ? 'i' : '!',
                          color: _hasOriginal ? kAccentYellow : kSemanticError,
                          backgroundColor: _hasOriginal
                              ? kSecondaryTag
                              : kSemanticError.withValues(alpha: 0.08),
                        ),
                        if (!_hasOriginal) ...[
                          SizedBox(height: 24.h),
                          InfoBox(
                            text: context.l10n.placeAddTip,
                          ),
                        ],
                        _section(context.l10n.placeSectionPlace, [
                          AppTextField(
                            controller: _name,
                            hintText: context.l10n.formName,
                            isRequired: true,
                            textCapitalization: TextCapitalization.words,
                            validator: _required,
                            enabled: !_isSubmitting,
                          ),
                          AnimatedReveal(
                            visible: !_withStops,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                AppTextField(
                                  controller: _address,
                                  hintText: _withStorefront
                                      ? context.l10n.placeAddressHint
                                      : context.l10n.placeAddressPrivate,
                                  isRequired: _withStorefront,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  validator: _withStorefront ? _required : null,
                                  enabled: !_isSubmitting,
                                  suffixIcon: Icon(Icons.search,
                                      color: Colors.grey[500]),
                                ),
                                if (_suggestions.isNotEmpty)
                                  _buildSuggestions(),
                                _gap(),
                                AppTextField(
                                  controller: _city,
                                  hintText: context.l10n.formCity,
                                  isRequired: true,
                                  textCapitalization: TextCapitalization.words,
                                  validator: _required,
                                  enabled: !_isSubmitting,
                                ),
                              ],
                            ),
                          ),
                          _gap(),
                          AppTextField(
                            controller: _country,
                            hintText: context.l10n.formCountry,
                            isRequired: true,
                            textCapitalization: TextCapitalization.words,
                            validator: _required,
                            enabled: !_isSubmitting,
                          ),
                          AnimatedReveal(
                            visible: _withStorefront && !_withStops,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                _buildPositionRow(),
                                if (_osmNotice != null) ...[
                                  SizedBox(height: 12.h),
                                  InfoBox(text: _osmNotice!),
                                ],
                              ],
                            ),
                          ),
                          _gap(),
                          AppTextField(
                            controller: _description,
                            hintText: _isSuggestion
                                ? context.l10n.formDescription
                                : context.l10n.placeDescriptionHint,
                            // Not to block a suggestion on a restaurant
                            // that has none
                            isRequired: !_isSuggestion,
                            textCapitalization: TextCapitalization.sentences,
                            minLines: 2,
                            maxLines: 5,
                            maxLength: 2000,
                            validator: _isSuggestion ? null : _required,
                            enabled: !_isSubmitting,
                          ),
                        ]),
                        _section(context.l10n.placeType, isRequired: true, [
                          Wrap(
                            spacing: 18.w,
                            runSpacing: 18.h,
                            children: [
                              for (final (value, label) in RestaurantTags.all)
                                _choiceChip(
                                  label,
                                  _tags.contains(value),
                                  () => setState(() => _tags.contains(value)
                                      ? _tags.remove(value)
                                      : _tags.add(value)),
                                  icon: restaurantTagIcon(value),
                                  iconColor: restaurantTagColor(value),
                                ),
                            ],
                          ),
                          AnimatedReveal(
                            visible: _isFoodTruck && _withStorefront,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _hasStops,
                                  onChanged: _isSubmitting
                                      ? null
                                      : (v) => setState(() => _hasStops = v),
                                  title: Text(context.l10n.stopMoves,
                                      style: AppTextStyles.bodyMedium15),
                                  subtitle: Text(
                                    context.l10n.stopMovesDetail,
                                    style: AppTextStyles.bodyRegular13
                                        .copyWith(color: Colors.grey[600]),
                                  ),
                                ),
                                AnimatedReveal(
                                  visible: _withStops,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(height: 12.h),
                                      Text(
                                          context.l10n.stopFirst,
                                          style: AppTextStyles.bodyRegular13
                                              .copyWith(
                                                  color: Colors.grey[600])),
                                      SizedBox(height: 18.h),
                                      for (var i = 0; i < _stops.length; i++)
                                        _buildStopCard(i),
                                      if (_stops.length < _maxStops)
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton.icon(
                                            onPressed: _isSubmitting
                                                ? null
                                                : () => _editStop(),
                                            icon: const Icon(Icons
                                                .add_location_alt_outlined),
                                            label: Text(
                                                context.l10n.stopAdd),
                                          ),
                                        ),
                                      _gap(),
                                      AppTextField(
                                        controller: _hoursNote,
                                        hintText: context.l10n.hoursNote,
                                        enabled: !_isSubmitting,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedReveal(
                            visible: _isCaterer,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: !_hasStorefront,
                                  onChanged: _isSubmitting
                                      ? null
                                      : (v) =>
                                          setState(() => _hasStorefront = !v),
                                  title: Text(context.l10n.placeNoShop,
                                      style: AppTextStyles.bodyMedium15),
                                  subtitle: Text(
                                    context.l10n.placeNoShopDetail,
                                    style: AppTextStyles.bodyRegular13
                                        .copyWith(color: Colors.grey[600]),
                                  ),
                                ),
                                AnimatedReveal(
                                  visible: !_hasStorefront,
                                  child: AppTextField(
                                    controller: _serviceArea,
                                    hintText:
                                        context.l10n.placeArea,
                                    isRequired: true,
                                    validator: _required,
                                    enabled: !_isSubmitting,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]),
                        _section(
                          context.l10n.placeService,
                          isRequired: !_isSuggestion,
                          subtitle: context.l10n.commonSeveralChoices,
                          [
                            Wrap(
                              spacing: 18.w,
                              runSpacing: 18.h,
                              children: [
                                for (final (value, label)
                                    in RestaurantServiceOptions.all)
                                  // Nothing to eat on site without storefront
                                  if (_withStorefront ||
                                      value != RestaurantServiceOptions.dineIn)
                                    _choiceChip(
                                      label,
                                      _serviceOptions.contains(value),
                                      () => setState(() =>
                                          _serviceOptions.contains(value)
                                              ? _serviceOptions.remove(value)
                                              : _serviceOptions.add(value)),
                                    ),
                              ],
                            ),
                          ],
                        ),
                        _section(context.l10n.placeVegan, isRequired: true, [
                          Wrap(
                            spacing: 18.w,
                            runSpacing: 18.h,
                            children: [
                              _choiceChip(
                                context.l10n.placeFullyVegan,
                                _veganStatus == VeganStatus.fullyVegan,
                                () => setState(() =>
                                    _veganStatus = VeganStatus.fullyVegan),
                              ),
                              _choiceChip(
                                context.l10n.placeVeganOptions,
                                _veganStatus == VeganStatus.veganOptions,
                                () => setState(() =>
                                    _veganStatus = VeganStatus.veganOptions),
                                selectedColor: kVeganOptionsOrange,
                              ),
                            ],
                          ),
                          AnimatedReveal(
                            visible: _veganStatus == VeganStatus.veganOptions,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                InfoBox(
                                  text: context.l10n.placeVeganOptionsTip,
                                  symbol: '!',
                                  color: kSemanticError,
                                  backgroundColor:
                                      kSemanticError.withValues(alpha: 0.08),
                                ),
                                _gap(),
                                AppTextField(
                                  controller: _veganOptions,
                                  hintText:
                                      context.l10n.placeVeganOptionsHint,
                                  isRequired: true,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  minLines: 2,
                                  maxLines: 5,
                                  maxLength: 2000,
                                  validator: _required,
                                  enabled: !_isSubmitting,
                                ),
                              ],
                            ),
                          ),
                          AnimatedReveal(
                            visible: _veganStatus != null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _hasGlutenFreeOptions,
                                  onChanged: _isSubmitting
                                      ? null
                                      : (v) => setState(
                                          () => _hasGlutenFreeOptions = v),
                                  title: Text(context.l10n.placeGlutenFree,
                                      style: AppTextStyles.bodyMedium15),
                                  subtitle: Text(
                                    context.l10n.placeGlutenFreeDetail,
                                    style: AppTextStyles.bodyRegular13
                                        .copyWith(color: Colors.grey[600]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedReveal(
                            visible: !_hasNoMenu,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _gap(),
                                AppTextField(
                                  controller: _menuUrl,
                                  hintText:
                                      context.l10n.placeMenuLink,
                                  keyboardType: TextInputType.url,
                                  enabled: !_isSubmitting,
                                ),
                              ],
                            ),
                          ),
                        ]),
                        AnimatedReveal(
                          visible: !_withStops,
                          child: _section(
                            _withStorefront
                                ? context.l10n.placeHours
                                : context.l10n.placeOrderHours,
                            isRequired: _hoursRequired,
                            subtitle: RestaurantTags.accommodations
                                    .any(_tags.contains)
                                ? context.l10n.placeHoursHotel
                                : _isCaterer && !_isSuggestion
                                    ? context.l10n.placeHoursCaterer
                                    : null,
                            [
                              if (_isSuggestion)
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _hoursUnknown,
                                  onChanged: _isSubmitting
                                      ? null
                                      : (v) => setState(
                                          () => _hoursUnknown = v ?? false),
                                  title: Text(context.l10n.placeHoursUnknown,
                                      style: AppTextStyles.bodyRegular15),
                                ),
                              AnimatedReveal(
                                visible: !_hoursUnknown,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    OpeningHoursEditor(
                                      slots: _hours,
                                      enabled: !_isSubmitting,
                                      onChanged: (slots) =>
                                          setState(() => _hours = slots),
                                    ),
                                    _gap(),
                                    AppTextField(
                                      controller: _hoursNote,
                                      hintText:
                                          context.l10n.placeHoursHint,
                                      enabled: !_isSubmitting,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedReveal(
                          visible: _asksMilkPrice,
                          child: _section(
                            context.l10n.placeMilk,
                            subtitle:
                                context.l10n.placeMilkDetail,
                            [
                              Wrap(
                                spacing: 18.w,
                                runSpacing: 18.h,
                                children: [
                                  for (final (price, label) in [
                                    (_MilkPrice.unknown, context.l10n.commonDontKnow),
                                    (_MilkPrice.noHotDrinks, context.l10n.placeMilkNone),
                                    (_MilkPrice.same, context.l10n.placeMilkSame),
                                    (
                                      _MilkPrice.plantCostsMore,
                                      context.l10n.placeMilkMore
                                    ),
                                    (
                                      _MilkPrice.cowCostsMore,
                                      context.l10n.placeMilkLess
                                    ),
                                  ])
                                    _choiceChip(
                                      label,
                                      _milkPrice == price,
                                      () => setState(() => _milkPrice = price),
                                      // Plant milk price compared to cow's
                                      icon: switch (price) {
                                        _MilkPrice.same => Icons.drag_handle,
                                        _MilkPrice.plantCostsMore =>
                                          Icons.trending_up,
                                        _MilkPrice.cowCostsMore =>
                                          Icons.trending_down,
                                        _ => null,
                                      },
                                      selectedColor: switch (price) {
                                        _MilkPrice.unknown => Colors.grey[600],
                                        _MilkPrice.plantCostsMore =>
                                          kSemanticError,
                                        _MilkPrice.cowCostsMore =>
                                          kSemanticSuccess,
                                        _ => null,
                                      },
                                      iconColor: switch (price) {
                                        _MilkPrice.plantCostsMore =>
                                          kSemanticError,
                                        _MilkPrice.cowCostsMore =>
                                          kSemanticSuccess,
                                        _ => Colors.grey[600],
                                      },
                                    ),
                                ],
                              ),
                              AnimatedReveal(
                                visible:
                                    _milkPrice == _MilkPrice.plantCostsMore ||
                                        _milkPrice == _MilkPrice.cowCostsMore,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _gap(),
                                    AppTextField(
                                      controller: _surcharge,
                                      hintText:
                                          context.l10n.placeMilkHint,
                                      isRequired: true,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                              decimal: true),
                                      enabled: !_isSubmitting,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedReveal(
                          key: _accessibilityKey,
                          visible: _withStorefront,
                          child: _section(
                            context.l10n.placeAccess,
                            subtitle: context.l10n.placeAccessDetail,
                            [
                              _questionLabel(context.l10n.placeEntrance),
                              Wrap(
                                spacing: 18.w,
                                runSpacing: 18.h,
                                children: [
                                  for (final (value, label) in [
                                    (null, context.l10n.commonDontKnow),
                                    ...EntranceAccess.all,
                                  ])
                                    _choiceChip(
                                      label,
                                      _entranceAccess == value,
                                      () => setState(
                                          () => _entranceAccess = value),
                                      selectedColor: _accessColor(value),
                                    ),
                                ],
                              ),
                              _gap(),
                              _questionLabel(
                                  context.l10n.placeToiletsQuestion),
                              _yesNoChips(_hasToilets, (v) {
                                _hasToilets = v;
                                // No toilets, so none fit for wheelchairs
                                if (v == false) _hasAccessibleToilets = null;
                              }),
                              AnimatedReveal(
                                visible: _hasToilets != false,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _gap(),
                                    _questionLabel(context.l10n.placeAccessibleToiletsQuestion),
                                    _yesNoChips(_hasAccessibleToilets, (v) {
                                      _hasAccessibleToilets = v;
                                      if (v == true) _hasToilets = true;
                                    }),
                                  ],
                                ),
                              ),
                              _gap(),
                              AppTextField(
                                controller: _accessibilityNote,
                                hintText: context.l10n.placeAccessHint,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 500,
                                enabled: !_isSubmitting,
                              ),
                            ],
                          ),
                        ),
                        _section(
                          context.l10n.placeContact,
                          isRequired: _contactRequired,
                          subtitle: !_withStorefront
                              ? context.l10n.placeContactOrder
                              : _contactRequired
                                  ? context.l10n.placeContactOne
                                  : context.l10n.commonOptional,
                          [
                            AppTextField(
                              controller: _phone,
                              hintText: context.l10n.formPhone,
                              keyboardType: TextInputType.phone,
                              // Digits and the usual separators, nothing else
                              // (the phone keyboard alone lets letters through)
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9+ .()-]')),
                              ],
                              validator: _phoneValidator,
                              enabled: !_isSubmitting,
                            ),
                            _gap(),
                            AppTextField(
                              controller: _website,
                              hintText: context.l10n.formWebsite,
                              keyboardType: TextInputType.url,
                              enabled: !_isSubmitting,
                            ),
                            _gap(),
                            AppTextField(
                              controller: _facebook,
                              hintText: context.l10n.formFacebook,
                              keyboardType: TextInputType.url,
                              enabled: !_isSubmitting,
                            ),
                            _gap(),
                            AppTextField(
                              controller: _instagram,
                              hintText: context.l10n.formInstagram,
                              enabled: !_isSubmitting,
                            ),
                          ],
                        ),
                        if (_isSuggestion) ...[
                          if (_removablePhotos.isNotEmpty)
                            _section(
                              context.l10n.placePhotosToRemove,
                              subtitle: context.l10n.placePhotosToRemoveDetail,
                              [_buildRemovablePhotos()],
                            ),
                          if (_removablePhotos.length > 1)
                            _section(
                              context.l10n.placeMainPhoto,
                              subtitle: context.l10n.placeMainPhotoSuggest,
                              [_buildFeaturedPicker()],
                            ),
                          _section(context.l10n.placeComment, subtitle: context.l10n.commonOptional, [
                            AppTextField(
                              controller: _comment,
                              hintText:
                                  context.l10n.placeCommentHint,
                              textCapitalization: TextCapitalization.sentences,
                              minLines: 2,
                              maxLines: 5,
                              maxLength: 2000,
                              enabled: !_isSubmitting,
                            ),
                          ]),
                        ] else ...[
                          if (_isEdit && _removablePhotos.isNotEmpty)
                            _section(
                              context.l10n.placeYourPhotos,
                              subtitle: context.l10n.placeYourPhotosDetail,
                              [_buildRemovablePhotos()],
                            ),
                          if (_isEdit && _keptPhotos.length > 1)
                            _section(
                              context.l10n.placeMainPhoto,
                              subtitle: context.l10n.placeMainPhotoChoose,
                              [_buildFeaturedPicker()],
                            ),
                          if (!_hasNoMenu)
                            _section(
                              _isEdit
                                  ? context.l10n.placeAddMenuPhotos
                                  : context.l10n.placeMenuPhotos,
                              subtitle: _veganStatus == VeganStatus.veganOptions
                                  ? context.l10n.placeMenuPhotosNeeded
                                  : context.l10n.placeMenuPhotosDetail,
                              [
                                PickedPhotosRow(
                                  photos: _menuPhotos,
                                  max: _maxPhotosPerUpload,
                                  enabled: !_isSubmitting,
                                  onChanged: (p) =>
                                      setState(() => _menuPhotos = p),
                                ),
                              ],
                            ),
                          Builder(builder: (context) {
                            // With photos already, the main one is picked
                            // among them
                            final picksMain = !_isEdit || _keptPhotos.isEmpty;
                            return _section(
                              _isEdit
                                  ? context.l10n.placeAddPlacePhotos
                                  : context.l10n.placePlacePhotos,
                              subtitle: picksMain && _placePhotos.length > 1
                                  ? context.l10n.placePlacePhotosDetail
                                  : context.l10n.placePlacePhotosNew,
                              [
                                PickedPhotosRow(
                                  photos: _placePhotos,
                                  max: _maxPhotosPerUpload,
                                  enabled: !_isSubmitting,
                                  onChanged: (p) =>
                                      setState(() => _placePhotos = p),
                                  featured: picksMain ? _mainPhoto : null,
                                  onFeaturedChanged: picksMain
                                      ? (photo) => setState(
                                          () => _chosenMainPhoto = photo)
                                      : null,
                                ),
                              ],
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(48.w, 18.h, 48.w, 24.h),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        FormErrorBanner(message: _error!),
                        SizedBox(height: 18.h),
                      ],
                      if (_progress != null) ...[
                        Text(_progress!,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyRegular13
                                .copyWith(color: Colors.grey[600])),
                        SizedBox(height: 12.h),
                      ],
                      ListenableBuilder(
                        listenable: _requiredFields,
                        builder: (context, _) => AppButton(
                          label: _isEdit
                              ? context.l10n.commonSave
                              : _isSuggestion
                                  ? context.l10n.placeSendSuggestion
                                  : context.l10n.commonSend,
                          backgroundColor: primary,
                          isLoading: _isSubmitting,
                          onPressed: _requiredFilled ? _submit : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
