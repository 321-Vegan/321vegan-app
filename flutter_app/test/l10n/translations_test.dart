import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/boycott_data.dart';

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Set<String> _placeholders(String text) =>
    RegExp(r'(?<![\w=])\{(\w+)[,}]').allMatches(text).map((m) => m[1]!).toSet();

Set<String> _citations(String text) =>
    RegExp(r'\[\d+\]').allMatches(text).map((m) => m[0]!).toSet();

void main() {
  final french = _read('lib/l10n/app_fr.arb');
  final english = _read('lib/l10n/app_en.arb');
  Set<String> keys(Map<String, dynamic> arb) =>
      arb.keys.where((key) => !key.startsWith('@')).toSet();

  test('every text is in both languages', () {
    expect(keys(english), keys(french));
    for (final key in keys(french)) {
      expect((french[key] as String).trim(), isNotEmpty, reason: key);
      expect((english[key] as String).trim(), isNotEmpty, reason: key);
    }
  });

  test('a text has the same placeholders in both languages', () {
    for (final key in keys(french)) {
      expect(_placeholders(english[key]), _placeholders(french[key]),
          reason: key);
    }
  });

  test('every text says where it is, for the translators', () {
    for (final key in keys(french)) {
      expect((french['@$key'] as Map?)?['description'], isNotNull, reason: key);
    }
  });

  test('straight apostrophes, and no trademark', () {
    for (final arb in [french, english]) {
      for (final key in keys(arb)) {
        expect(arb[key], isNot(contains('’')), reason: key);
        expect((arb[key] as String).toLowerCase(), isNot(contains('veganuary')),
            reason: key);
      }
    }
  });

  test('every additive has a name in English, and its description', () {
    final items = _read('lib/assets/scanner/e_numbers.json')['items'] as List;
    for (final item in items.cast<Map<String, dynamic>>()) {
      final code = item['e_number'] as String;
      expect(item['name'], isNotEmpty, reason: code);
      expect((item['description_en'] ?? '').isEmpty,
          (item['description_fr'] ?? '').isEmpty,
          reason: code);
    }
  });

  test('the brand warnings cite the same sources in both languages', () {
    for (final group in BoycottData.groups) {
      expect(_citations(group.reasonEn), _citations(group.reason),
          reason: group.name);
    }
    for (final other in BoycottData.others) {
      expect(_citations(other.reasonEn), _citations(other.reason),
          reason: other.display);
    }
  });
}
