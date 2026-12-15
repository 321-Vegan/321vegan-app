import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/email.dart';

void main() {
  test('accepts common addresses', () {
    expect(isValidEmail('louis@gmail.com'), isTrue);
    expect(isValidEmail('louis.lambrecht@sub.domain.fr'), isTrue);
    expect(isValidEmail("o'brien_x-y@test.co.uk"), isTrue);
  });

  test('accepts + aliases', () {
    expect(isValidEmail('louis+321vegan@gmail.com'), isTrue);
  });

  test('accepts extensions longer than 4 letters', () {
    expect(isValidEmail('contact@resto.travel'), isTrue);
    expect(isValidEmail('hello@studio.photography'), isTrue);
  });

  test('ignores the spaces around, as the email is sent trimmed', () {
    expect(isValidEmail(' louis@gmail.com '), isTrue);
  });

  test('rejects what is not an email', () {
    expect(isValidEmail(''), isFalse);
    expect(isValidEmail('louis'), isFalse);
    expect(isValidEmail('louis@gmail'), isFalse);
    expect(isValidEmail('@gmail.com'), isFalse);
    expect(isValidEmail('louis@@gmail.com'), isFalse);
    expect(isValidEmail('louis lambrecht@gmail.com'), isFalse);
  });
}
