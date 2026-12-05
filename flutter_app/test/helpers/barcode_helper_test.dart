import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/barcode_helper.dart';

void main() {
  test('accepts valid EAN-13, EAN-8 and 12-digit UPC codes', () {
    expect(BarcodeHelper.isValid('3770018078854'), isTrue);
    expect(BarcodeHelper.isValid('96385074'), isTrue);
    expect(BarcodeHelper.isValid('036000291452'), isTrue);
  });

  test('rejects a wrong check digit', () {
    expect(BarcodeHelper.isValid('3770018078855'), isFalse);
  });

  // A Code 128 on the pack can hold anything (lot, logistics): it must be
  // rejected, not crash the checksum.
  test('rejects codes that are not only digits', () {
    expect(BarcodeHelper.isValid('V0726'), isFalse);
    expect(BarcodeHelper.isValid('LOT-2026'), isFalse);
    expect(BarcodeHelper.isValid('377001807885A'), isFalse);
    expect(BarcodeHelper.isValid(''), isFalse);
  });
}
