import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/scan_result.dart';

ScanResult _result(String? productType) => ScanResult(
      code: '3017620422003',
      name: 'Produit',
      brand: 'Marque',
      status: ScanStatus.vegan,
      productType: productType,
    );

void main() {
  test('only food has scores', () {
    expect(_result('FOOD').hasScores, isTrue);
    expect(_result('COSMETIC').hasScores, isFalse);
    expect(_result('HOUSEHOLD').hasScores, isFalse);
    // A database exported before the column: treated as food.
    expect(_result(null).hasScores, isTrue);
  });

  test('the brand answer copy keeps the product type', () {
    final copy = _result('COSMETIC').withBrandAnswer('answers/photo.webp');
    expect(copy.brandAnswer, 'answers/photo.webp');
    expect(copy.hasScores, isFalse);
  });
}
