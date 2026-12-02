import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/product_of_interest.dart';
import 'package:vegan_app/models/vegandex_progress.dart';

ProductOfInterest _product(String ean) => ProductOfInterest(
      ean: ean,
      name: 'Produit',
      image: '',
      type: 'popular',
      categoryId: 1,
      brandId: 1,
      id: int.parse(ean),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      categoryName: '',
      brandName: 'Marque',
    );

void main() {
  test('counts the collected products among those of the Vegandex', () {
    final progress = VegandexProgress.of(
      [_product('1'), _product('2'), _product('3')],
      // '9' is no longer in the Vegandex: not counted
      {'1', '3', '9'},
    );
    expect(progress.collected, 2);
    expect(progress.total, 3);
    expect(progress.label, '2/3');
  });

  test('nothing collected without an account', () {
    expect(VegandexProgress.collectedEans(null), isEmpty);
  });
}
