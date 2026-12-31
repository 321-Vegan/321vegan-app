import 'package:vegan_app/models/brand_tree.dart';

/// Outcome of looking up a scanned barcode in the local product database.
enum ScanStatus {
  /// In the database and approved: the product is vegan.
  vegan,

  /// In the database but rejected ('R'): the product is not vegan.
  notVegan,

  /// In the database, pending manual verification ('M').
  pending,

  /// Submitted before but the product could not be identified ('N').
  notFound,

  /// Not in the database, but this user already submitted it.
  alreadyScanned,

  /// Not in the database.
  unknown,
}

/// Typed result of a barcode lookup, displayed by the scan UI.
class ScanResult {
  final String code;

  /// Empty when unknown, like [brand]: "Produit inconnu" is only written by
  /// the screens, in the app's language. The barcode for a product not in
  /// the database.
  final String name;
  final String brand;

  /// The group the brand belongs to, null for a brand on its own.
  final BrandGroup? brandGroup;
  final ScanStatus status;
  final bool hasNonVeganOldRecipe;
  final String? problem;
  final bool biodynamic;

  /// Object-storage key of the photo of the brand's reply, when one exists.
  final String? brandAnswer;

  /// Category from the API: 'FOOD', 'COSMETIC' or 'HOUSEHOLD'. Null when
  /// the product isn't in the database, or the database predates the
  /// column (then treated as food).
  final String? productType;

  const ScanResult({
    required this.code,
    required this.name,
    required this.brand,
    this.brandGroup,
    required this.status,
    this.hasNonVeganOldRecipe = false,
    this.problem,
    this.biodynamic = false,
    this.brandAnswer,
    this.productType,
  });

  ScanResult withBrandAnswer(String? brandAnswer) => ScanResult(
        code: code,
        name: name,
        brand: brand,
        brandGroup: brandGroup,
        status: status,
        hasNonVeganOldRecipe: hasNonVeganOldRecipe,
        problem: problem,
        biodynamic: biodynamic,
        brandAnswer: brandAnswer,
        productType: productType,
      );

  /// EAN-8 barcodes can collide across products, so the UI shows a warning.
  bool get isEan8 => code.length == 8;

  /// Only food has a Nutri-Score and Green-Score: for a cosmetic or a
  /// household product, OpenFoodFacts isn't queried and no score is shown.
  bool get hasScores => productType == null || productType == 'FOOD';
}
