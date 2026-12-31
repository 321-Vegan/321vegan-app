import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/slug.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/services/language_service.dart';

typedef _Texts = Map<String, String>;

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// The translated texts: an empty one isn't yet.
_Texts _texts(String path) => {
      for (final MapEntry(:key, :value) in _read(path).entries)
        if (!key.startsWith('@') && (value as String).trim().isNotEmpty)
          key: value
    };

Set<String> _placeholders(String text) =>
    RegExp(r'(?<![\w=])\{(\w+)[,}]').allMatches(text).map((m) => m[1]!).toSet();

Set<String> _citations(String text) =>
    RegExp(r'\[\d+\]').allMatches(text).map((m) => m[0]!).toSet();

/// The languages being translated: they may lack texts, not have wrong ones.
/// To take out of here once one is offered to everyone.
const _inProgress = {'it'};

void main() {
  for (final (name, folder, extension) in [
    ("the app's texts", 'lib/l10n/app_', '.arb'),
    ("the data's texts", 'lib/assets/content/content_', '.json'),
  ]) {
    group(name, () {
      final french = _texts('${folder}fr$extension');
      final translations = {
        for (final code in ['en', 'it']) code: _texts('$folder$code$extension'),
      };

      test('every text is in every language', () {
        expect(french, isNotEmpty);
        for (final MapEntry(key: code, value: texts) in translations.entries) {
          expect(texts.keys.toSet().difference(french.keys.toSet()), isEmpty,
              reason: '$code: texts that are not in French');
          if (_inProgress.contains(code)) continue;
          expect(french.keys.toSet().difference(texts.keys.toSet()), isEmpty,
              reason: '$code: texts not translated');
        }
      });

      test('a translation has the placeholders and sources of the French', () {
        for (final MapEntry(key: code, value: texts) in translations.entries) {
          for (final MapEntry(:key, value: text) in texts.entries) {
            expect(_placeholders(text), _placeholders(french[key]!),
                reason: '$code: $key');
            expect(_citations(text), _citations(french[key]!),
                reason: '$code: $key');
          }
        }
      });

      test('straight apostrophes, and no trademark', () {
        for (final texts in [french, ...translations.values]) {
          for (final MapEntry(:key, value: text) in texts.entries) {
            expect(text, isNot(contains('’')), reason: key);
            expect(text.toLowerCase(), isNot(contains('veganuary')),
                reason: key);
          }
        }
      });
    });
  }

  test('every text of the app says where it is, for the translators', () {
    final french = _read('lib/l10n/app_fr.arb');
    for (final key in french.keys.where((key) => !key.startsWith('@'))) {
      expect((french['@$key'] as Map?)?['description'], isNotNull, reason: key);
    }
  });

  group('the data has its texts, and the reverse', () {
    final french = _texts('lib/assets/content/content_fr.json');
    Set<String> keys(String prefix) =>
        french.keys.where((key) => key.startsWith(prefix)).toSet();

    test('brands to avoid', () {
      expect(keys('brand.'), {
        for (final group in BoycottData.groups) 'brand.${group.id}',
        for (final other in BoycottData.others) 'brand.${other.id}',
      });
    });

    test('additives', () {
      final items = _read('lib/assets/scanner/e_numbers.json')['items'] as List;
      final codes = {for (final item in items) item['e_number'] as String};
      expect(keys('additive.').where((key) => key.endsWith('.name')).toSet(),
          {for (final code in codes) 'additive.$code.name'});
      expect(keys('additive.').map((key) => key.split('.')[1]).toSet(), codes);
    });

    test('two reasons are not typed the same way', () {
      final reasons = keys('reason.').map((key) => foldAccents(french[key]!));
      expect(reasons.toSet().length, reasons.length);
    });
  });

  test('a text not translated yet is in English', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LanguageService.italianEnabled = true;
    LanguageService.locale.value = LanguageService.italian;
    addTearDown(() {
      LanguageService.italianEnabled = false;
      LanguageService.locale.value = LanguageService.french;
    });
    await ContentTexts.load();
    final italian = _texts('lib/assets/content/content_it.json');
    final english = _texts('lib/assets/content/content_en.json');
    for (final key in english.keys) {
      expect(ContentTexts.find(key), italian[key] ?? english[key]);
    }
    expect(ContentTexts.find('brand.none'), isNull);
  });
}
