import 'package:vegan_app/helpers/database_helper.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/models/brand_tree.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/services/api_service.dart';

class ProductInfoHelper {
  /// The brand with its parents ("Alesto, Lidl"), since a brand can be to
  /// avoid only because of its group, and that group. By name when the product
  /// was updated from the API ([refreshFromApi]), which only keeps that.
  static Future<({String brand, BrandGroup? group})> _resolveBrand(
      Map<String, dynamic> product) async {
    final brandId = product['brand_id'] as int?;
    final name = (product['brand'] as String?)?.replaceAll('&quot;', "'");
    try {
      final tree = await DatabaseHelper.instance.brandTree;
      return (
        brand: tree.fullName(brandId: brandId, name: name) ?? name ?? '',
        group: tree.groupOf(brandId: brandId, name: name),
      );
    } catch (_) {
      // Must not hide the result of the scan
      return (brand: name ?? '', group: null);
    }
  }

  static Future<ScanResult> getProductInfo(String barcode) async {
    final dbResult = await DatabaseHelper.instance.queryProduct(barcode);

    if (dbResult.isEmpty) {
      final isAlreadyScanned =
          await PreferencesHelper.isCodeInPreferences(barcode);
      if (isAlreadyScanned) {
        final submitted =
            await PreferencesHelper.getSubmittedProductInfo(barcode);
        return ScanResult(
          code: barcode,
          name: submitted?['name']?.isNotEmpty == true
              ? submitted!['name']!
              : '',
          brand: submitted?['brand']?.isNotEmpty == true
              ? submitted!['brand']!
              : '',
          status: ScanStatus.alreadyScanned,
        );
      }
      return ScanResult(
        code: barcode,
        name: barcode,
        brand: '',
        status: ScanStatus.unknown,
      );
    }

    final product = dbResult.first;
    final status = product['status'] as String?;

    String productName = ((product['name'] as String?) ?? '')
        .replaceAll('&quot;', "'");

    final (:brand, :group) = await _resolveBrand(product);

    bool isBiodynamie = product['biodynamie'] == 'Y';

    // R/M/N are the backend's raw status codes; anything else is approved.
    final scanStatus = switch (status) {
      'R' => ScanStatus.notVegan,
      'M' => ScanStatus.pending,
      'N' => ScanStatus.notFound,
      _ => ScanStatus.vegan,
    };

    return ScanResult(
      code: product['code']?.toString() ?? barcode,
      name: productName,
      brand: brand,
      brandGroup: group,
      status: scanStatus,
      hasNonVeganOldRecipe: product['has_non_vegan_old_receipe'] == 1,
      problem: product['problem'] as String?,
      biodynamic: status != 'M' && status != 'N' ? isBiodynamie : false,
      productType: product['product_type'] as String?,
    );
  }

  /// Fetches this barcode's product from the API and reconciles any
  /// differing fields into the local database, so the currently displayed
  /// (and future) scans reflect the server's up-to-date data. Returns true
  /// if the local row was created/updated, along with the brand's reply
  /// photo key (not stored locally, so only known after this fetch).
  static Future<({bool changed, String? brandAnswer})> refreshFromApi(
      String barcode) async {
    final apiProduct = await ApiService.getProductByEan(ean: barcode);
    if (apiProduct == null) return (changed: false, brandAnswer: null);

    // Mirrors the server's export filter (export.py): never let an
    // unpublished/unreviewed state overwrite the local data.
    const publishedStates = {'PUBLISHED', 'NEED_CONTACT', 'WAITING_BRAND_REPLY'};
    if (!publishedStates.contains(apiProduct.state)) {
      return (changed: false, brandAnswer: null);
    }
    final brandAnswer = apiProduct.brandAnswer;

    final status = switch (apiProduct.status) {
      'NON_VEGAN' => 'R',
      'MAYBE_VEGAN' => 'M',
      'NOT_FOUND' => 'N',
      _ => 'V',
    };

    final name = apiProduct.name?.trim();
    final brand = apiProduct.brand?.name ?? apiProduct.description?.trim();
    final problem = status == 'R' ? apiProduct.problemDescription : null;
    final hasNonVeganOldRecipe = apiProduct.hasNonVeganOldReceipe ?? false;

    final existing = await DatabaseHelper.instance.queryProduct(barcode);
    if (existing.isNotEmpty) {
      final row = existing.first;
      final unchanged = row['name'] == name &&
          row['brand'] == brand &&
          row['brand_id'] == null &&
          row['status'] == status &&
          (row['biodynamie'] == 'Y') == apiProduct.biodynamic &&
          row['problem'] == problem &&
          (row['has_non_vegan_old_receipe'] == 1) == hasNonVeganOldRecipe &&
          row['product_type'] == apiProduct.productType;
      if (unchanged) return (changed: false, brandAnswer: brandAnswer);
    }

    await DatabaseHelper.instance.upsertProduct(
      code: barcode,
      name: name,
      brand: brand,
      status: status,
      biodynamic: apiProduct.biodynamic,
      problem: problem,
      hasNonVeganOldRecipe: hasNonVeganOldRecipe,
      productType: apiProduct.productType,
    );
    return (changed: true, brandAnswer: brandAnswer);
  }
}
