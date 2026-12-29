import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show rootBundle, FilteringTextInputFormatter;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:vegan_app/helpers/barcode_helper.dart';
import 'package:vegan_app/helpers/database_helper.dart';
import 'package:vegan_app/helpers/helper.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/e_number.dart';
import 'package:vegan_app/services/analytics_service.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/themes/app_colors.dart';
import 'package:vegan_app/themes/app_shapes.dart';
import 'package:vegan_app/themes/app_text_styles.dart';
import 'package:vegan_app/widgets/shared/app_background.dart';
import 'package:vegan_app/widgets/shared/app_card.dart';
import 'package:vegan_app/widgets/shared/empty_state_view.dart';
import 'package:vegan_app/widgets/shared/info_box.dart';
import 'package:vegan_app/widgets/shared/search_field.dart';

/// The chips of [ProductSearchPage] (Code-barres, Cosmétiques, Additifs).
enum ProductSearchCategory { aliment, cosmetique, additif }

/// Unified product search page: one search field, category chips, results
/// below (Additifs, Cosmétiques, Code-barres). Picking a barcode result (or
/// typing a valid one) pops this page with the code so the Scan page can
/// run it through the same pipeline as a camera scan.
class ProductSearchPage extends StatefulWidget {
  /// Shown first, instead of the one picked last time (e.g. "Cosmétique"
  /// from a Veganuary link).
  final ProductSearchCategory? initialCategory;

  const ProductSearchPage({super.key, this.initialCategory});

  @override
  State<ProductSearchPage> createState() => _ProductSearchPageState();
}

class _ProductSearchPageState extends State<ProductSearchPage> {
  late ProductSearchCategory _category =
      widget.initialCategory ?? ProductSearchCategory.cosmetique;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  List<ENumberItem> _eNumbers = [];
  List<CosmeticItem> _cosmeticResults = [];
  List<Map<String, dynamic>> _barcodeResults = [];
  String? _barcodeError;

  /// The search the results shown are for; null while it runs, or when there
  /// is none (barcode too short). Screen readers only hear their count then.
  String? _searchedQuery;

  /// The chip last sent to the usage statistics.
  ProductSearchCategory? _trackedCategory;

  @override
  void initState() {
    super.initState();
    _loadENumbers();
    if (widget.initialCategory == null) {
      _loadLastSearchCategory().whenComplete(_trackCategory);
    } else {
      _trackCategory();
    }
  }

  Future<void> _loadLastSearchCategory() async {
    final saved = await PreferencesHelper.getLastSearchCategoryPref();
    if (saved == null || !mounted) return;
    for (final category in ProductSearchCategory.values) {
      if (category.name == saved && category != _category) {
        setState(() => _category = category);
        break;
      }
    }
  }

  bool get _english => LanguageService.isEnglish;

  /// Each chip is a screen of its own in the usage statistics.
  void _trackCategory() {
    if (!mounted || _category == _trackedCategory) return;
    _trackedCategory = _category;
    AnalyticsService.searchCategory(switch (_category) {
      ProductSearchCategory.aliment => 'Code-barres',
      ProductSearchCategory.cosmetique => 'Cosmétiques',
      ProductSearchCategory.additif => 'Additifs',
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadENumbers() async {
    final jsonData =
        await rootBundle.loadString('lib/assets/scanner/e_numbers.json');
    final jsonItems = jsonDecode(jsonData)['items'] as List;
    if (!mounted) return;
    setState(() {
      _eNumbers = jsonItems
          .map((item) => ENumberItem.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  void _onSearchChanged(String value) {
    setState(() {
      _query = value;
      _searchedQuery = null;
      _barcodeError = null;
    });
    if (_category == ProductSearchCategory.cosmetique) {
      _searchCosmetics(value);
    } else if (_category == ProductSearchCategory.aliment) {
      _searchBarcodes(value);
    }
  }

  void _selectCategory(ProductSearchCategory category) {
    if (category == _category) return;
    setState(() {
      _category = category;
      _searchedQuery = null;
      _barcodeError = null;
    });
    PreferencesHelper.setLastSearchCategoryPref(category.name);
    _trackCategory();
    if (category == ProductSearchCategory.cosmetique && _query.isNotEmpty) {
      _searchCosmetics(_query);
    } else if (category == ProductSearchCategory.aliment && _query.isNotEmpty) {
      _searchBarcodes(_query);
    }
  }

  Future<void> _searchBarcodes(String query) async {
    final prefix = query.trim();
    if (prefix.length < 3) {
      setState(() => _barcodeResults = []);
      return;
    }
    final results = await DatabaseHelper.instance
        .queryProductsByCodePrefix(prefix, limit: 20);
    if (!mounted || query != _query) return;
    setState(() {
      _barcodeResults = results;
      _searchedQuery = query;
    });
  }

  /// Lets the user proceed with a typed code even if it has no local
  /// suggestion; the real lookup happens back on the Scan page.
  void _submitBarcode(String raw) {
    if (_category != ProductSearchCategory.aliment) return;
    if (!BarcodeHelper.isValid(raw)) {
      setState(() => _barcodeError = context.l10n.searchBarcodeInvalid);
      return;
    }
    Navigator.of(context).pop(raw.trim());
  }

  void _selectBarcodeResult(String code) {
    Navigator.of(context).pop(code);
  }

  Future<void> _searchCosmetics(String query) async {
    if (query.isEmpty) {
      setState(() => _cosmeticResults = []);
      return;
    }
    final dbResult = await DatabaseHelper.instance.queryCosmeticByName(query);
    if (!mounted || query != _query) return;
    setState(() {
      _searchedQuery = query;
      _cosmeticResults = dbResult
          .map((item) => CosmeticItem(
                name: item['brand'] as String,
                vegan: (item['vegan'] as String).toUpperCase() == 'Y',
                crueltyFree: (item['cf'] as String).toUpperCase() == 'Y',
              ))
          .toList();
    });
  }

  List<ENumberItem> get _filteredENumbers {
    if (_query.isEmpty) return [];
    final normalizedQuery = _query.toLowerCase();
    final isENumberSearch =
        RegExp(r'^(e?\d+[a-zA-Z]*)$', caseSensitive: false)
            .hasMatch(normalizedQuery);
    return isENumberSearch
        ? _filterByENumber(normalizedQuery)
        : _filterByName(normalizedQuery);
  }

  List<ENumberItem> _filterByENumber(String query) {
    final exactMatches =
        _eNumbers.where((e) => e.eNumber.toLowerCase() == query).toList();
    final partialMatches = _eNumbers
        .where((e) =>
            e.eNumber.toLowerCase().contains(query) &&
            e.eNumber.toLowerCase() != query)
        .toList();
    return [...exactMatches, ...partialMatches];
  }

  List<ENumberItem> _filterByName(String query) => _eNumbers
      .where((e) => e.matchesName(query, english: _english))
      .toList();

  String get _searchHint => switch (_category) {
        ProductSearchCategory.additif => context.l10n.searchAdditiveHint,
        ProductSearchCategory.cosmetique => context.l10n.searchCosmeticHint,
        ProductSearchCategory.aliment => context.l10n.searchBarcodeHint,
      };

  String get _emptyPromptTitle => switch (_category) {
        ProductSearchCategory.additif => context.l10n.searchAdditiveStart,
        ProductSearchCategory.cosmetique => context.l10n.searchCosmeticStart,
        ProductSearchCategory.aliment => context.l10n.searchBarcodeStart,
      };

  String get _emptyPromptSubtitle => switch (_category) {
        ProductSearchCategory.aliment => context.l10n.searchBarcodeStartDetail,
        _ => context.l10n.searchNameStartDetail,
      };

  @override
  Widget build(BuildContext context) {
    final List<Object> results = switch (_category) {
      ProductSearchCategory.additif => _filteredENumbers,
      ProductSearchCategory.cosmetique => _cosmeticResults,
      ProductSearchCategory.aliment => _barcodeResults,
    };
    final hasQuery = _query.isNotEmpty;
    final isAliment = _category == ProductSearchCategory.aliment;
    // Additives are searched on the spot
    final searched =
        _searchedQuery == _query || _category == ProductSearchCategory.additif;

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            context.l10n.searchTitle,
            style: AppTextStyles.baloo22,
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: kTextPrimary,
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              SizedBox(height: 12.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 48.w),
                child: SearchField(
                  controller: _searchController,
                  hintText: _searchHint,
                  autofocus: true,
                  onChanged: _onSearchChanged,
                  onSubmitted: isAliment ? _submitBarcode : null,
                  keyboardType:
                      isAliment ? TextInputType.number : TextInputType.text,
                  inputFormatters: isAliment
                      ? [FilteringTextInputFormatter.digitsOnly]
                      : null,
                ),
              ),
              if (isAliment && _barcodeError != null)
                Padding(
                  padding: EdgeInsets.only(top: 8.h, left: 60.w, right: 48.w),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        _barcodeError!,
                        style:
                            TextStyle(color: kSemanticError, fontSize: 33.sp),
                      ),
                    ),
                  ),
                ),
              SizedBox(height: 30.h),
              SizedBox(
                height: 144.w,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: 48.w),
                  children: [
                    _buildCategoryChip(
                      label: context.l10n.searchBarcode,
                      icon: CupertinoIcons.barcode_viewfinder,
                      isSelected: _category == ProductSearchCategory.aliment,
                      enabled: true,
                      onTap: () => _selectCategory(ProductSearchCategory.aliment),
                    ),
                    SizedBox(width: 24.w),
                    _buildCategoryChip(
                      label: context.l10n.searchCosmetic,
                      icon: Icons.soap_rounded,
                      isSelected: _category == ProductSearchCategory.cosmetique,
                      enabled: true,
                      onTap: () => _selectCategory(ProductSearchCategory.cosmetique),
                    ),
                    SizedBox(width: 24.w),
                    _buildCategoryChip(
                      label: context.l10n.searchAdditive,
                      icon: Icons.science,
                      isSelected: _category == ProductSearchCategory.additif,
                      enabled: true,
                      onTap: () => _selectCategory(ProductSearchCategory.additif),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 60.h),
              Expanded(
                child: !hasQuery
                    ? EmptyStateView(
                        title: _emptyPromptTitle,
                        subtitle: _emptyPromptSubtitle,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 48.w),
                            child: Semantics(
                              container: true,
                              header: true,
                              liveRegion: searched,
                              child: Text(
                                context.l10n.searchResults(results.length),
                                semanticsLabel: searched
                                    ? context.l10n
                                        .searchResultsSpoken(results.length)
                                    : context.l10n.searchResultsPending,
                                style: AppTextStyles.baloo22,
                              ),
                            ),
                          ),
                          SizedBox(height: 20.h),
                          Expanded(
                            child: results.isEmpty
                                ? (isAliment && BarcodeHelper.isValid(_query))
                                    ? EmptyStateView(
                                        title: context.l10n.searchNoBarcode,
                                        subtitle:
                                            context.l10n.searchNoBarcodeDetail,
                                        buttonLabel: context.l10n.searchUseBarcode,
                                        onButtonTap: () =>
                                            _submitBarcode(_query),
                                      )
                                    : EmptyStateView(
                                        title: context.l10n.searchNoResult,
                                        subtitle:
                                            context.l10n.searchNoResultDetail,
                                      )
                                : ListView.separated(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 48.w, vertical: 8.h),
                                    itemCount: results.length,
                                    separatorBuilder: (_, __) =>
                                        SizedBox(height: 20.h),
                                    itemBuilder: (context, index) {
                                      final item = results[index];
                                      if (item is CosmeticItem) {
                                        return _buildCosmeticCard(item);
                                      }
                                      if (item is Map<String, dynamic>) {
                                        return _buildBarcodeCard(item);
                                      }
                                      return _buildAdditiveCard(
                                          item as ENumberItem);
                                    },
                                  ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      enabled: enabled,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Container(
            // Same height as the search bar/action buttons above.
            height: 144.w,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: 39.w),
            decoration: ShapeDecoration(
              color: isSelected ? kPrimaryTag : Colors.white,
              shape: squircleBorder(
                radius: 36.r,
                side: BorderSide(
                  color: isSelected ? primaryColor : kBorderDefault,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 60.sp,
                    color: isSelected ? primaryColor : kTextPrimary),
                SizedBox(width: 21.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 38.sp,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected ? primaryColor : kTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBarcodeCard(Map<String, dynamic> product) {
    final code = product['code']?.toString() ?? '';
    final name = ((product['name'] as String?) ??
            context.l10n.commonUnknownProduct)
        .replaceAll('&quot;', "'");
    final brand =
        ((product['brand'] as String?) ?? '').replaceAll('&quot;', "'");
    final (statusColor, statusLabel) = switch (product['status']) {
      'R' => (kSemanticError, context.l10n.statusNotVegan),
      'M' => (Colors.orange, context.l10n.statusUnderReview),
      'N' => (Colors.grey, context.l10n.statusMissingInfo),
      _ => (
          Theme.of(context).colorScheme.primary,
          // Not considered vegan, like on the scan card
          product['biodynamie'] == 'Y'
              ? context.l10n.searchPlantBasedBiodynamic
              : context.l10n.statusVegan
        ),
    };
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        onTap: () => _selectBarcodeResult(code),
        child: AppCard(
          radius: 36.r,
          padding: EdgeInsets.symmetric(horizontal: 60.w, vertical: 45.h),
          child: Row(
            children: [
              // The color alone gives the status
              Semantics(
                label: statusLabel,
                child: Container(
                  width: 20.w,
                  height: 20.w,
                  decoration:
                      BoxDecoration(color: statusColor, shape: BoxShape.circle),
                ),
              ),
              SizedBox(width: 20.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brand.isNotEmpty ? '$name - $brand' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.baloo17,
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      code,
                      // Digit by digit, not as one huge number
                      semanticsLabel: code.split('').join(' '),
                      style: TextStyle(
                        fontSize: 34.sp,
                        color: Colors.grey[600],
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 48.sp, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCosmeticCard(CosmeticItem cosmetic) {
    return AppCard(
      radius: 36.r,
      padding: EdgeInsets.symmetric(horizontal: 60.w, vertical: 45.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cosmetic.name,
            style: AppTextStyles.baloo17,
          ),
          SizedBox(height: 16.h),
          if (!cosmetic.vegan && cosmetic.crueltyFree) ...[
            InfoBox(
              text: context.l10n.cosmeticNotFullyVegan,
              symbol: '!',
            ),
            SizedBox(height: 12.h),
          ],
          if (cosmetic.crueltyFree) ...[
            _buildStatusRow(
              icon: cosmetic.vegan ? Icons.check_circle : Icons.info,
              color: cosmetic.vegan ? kSemanticSuccess : Colors.orange,
              text: cosmetic.vegan
                  ? context.l10n.cosmeticVegan
                  : context.l10n.cosmeticCheck,
            ),
            SizedBox(height: 8.h),
          ],
          _buildStatusRow(
            icon: cosmetic.crueltyFree ? Icons.check_circle : Icons.close,
            color: cosmetic.crueltyFree ? kSemanticSuccess : kSemanticError,
            text: cosmetic.crueltyFree
                ? context.l10n.cosmeticCrueltyFree
                : context.l10n.cosmeticNotCrueltyFree,
          ),
        ],
      ),
    );
  }

  Widget _buildAdditiveCard(ENumberItem item) {
    final color = _stateColor(item.state);
    final description = item.displayDescription(english: _english);
    return AppCard(
      radius: 36.r,
      padding: EdgeInsets.symmetric(horizontal: 60.w, vertical: 45.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${item.displayName(english: _english)} (${item.eNumber})',
            style: AppTextStyles.baloo17,
          ),
          SizedBox(height: 16.h),
          _buildStatusRow(
            icon: _stateIcon(item.state),
            color: color,
            text: _stateLabel(item.state),
          ),
          if (description.isNotEmpty) ...[
            SizedBox(height: 16.h),
            Text(
              description,
              style: TextStyle(fontSize: 34.sp, color: Colors.grey[600]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 44.sp),
        SizedBox(width: 12.w),
        Text(
          text,
          style: AppTextStyles.bodyMedium15.copyWith(color: color),
        ),
      ],
    );
  }

  Color _stateColor(String state) => switch (state) {
        'vegan' => kSemanticSuccess,
        'carniste' => kSemanticError,
        'Ça dépend' => Colors.orange,
        _ => Colors.grey,
      };

  /// The states are written in French in the additives' file.
  String _stateLabel(String state) => switch (state) {
        'vegan' => context.l10n.additiveVegan,
        'carniste' => context.l10n.additiveNotVegan,
        'Ça dépend' => context.l10n.additiveDepends,
        _ => state.toCapitalized(),
      };

  IconData _stateIcon(String state) => switch (state) {
        'vegan' => Icons.check_circle,
        'carniste' => Icons.close_outlined,
        'Ça dépend' => Icons.help_outline,
        _ => Icons.info_outline,
      };
}

class CosmeticItem {
  final String name;
  final bool vegan;
  final bool crueltyFree;

  CosmeticItem({
    required this.name,
    required this.vegan,
    required this.crueltyFree,
  });
}
