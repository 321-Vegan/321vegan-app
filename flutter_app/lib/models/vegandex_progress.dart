import 'product_of_interest.dart';
import 'scanned_product.dart';
import 'user.dart';

/// How much of the Vegandex the user has collected: the products of
/// interest they scanned in a shop out of all of them. The same count on the
/// Vegandex page's illustration and on its row in the settings.
class VegandexProgress {
  final int collected;
  final int total;

  const VegandexProgress({required this.collected, required this.total});

  factory VegandexProgress.of(
    List<ProductOfInterest> products,
    Set<String> collectedEans,
  ) {
    return VegandexProgress(
      collected: products.where((p) => collectedEans.contains(p.ean)).length,
      total: products.length,
    );
  }

  /// EANs of the products [user] has collected.
  static Set<String> collectedEans(User? user) => {
        for (final sp in user?.scannedProducts ?? const <ScannedProduct>[])
          sp.ean,
      };

  /// "25/37".
  String get label => '$collected/$total';
}
