import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:vegan_app/services/language_service.dart';

/// The texts that come with the app's data: brands to avoid, additives,
/// reasons why a product isn't vegan, avatars. One file per language
/// (lib/assets/content/content_fr.json is the reference), looked up by key;
/// the app's other texts are in lib/l10n/*.arb.
class ContentTexts {
  ContentTexts._();

  static final Map<String, Map<String, String>> _texts = {};

  /// At startup, after [LanguageService.init]: read without waiting then.
  static Future<void> load() async {
    for (final locale in LanguageService.supported) {
      final code = locale.languageCode;
      final json =
          await rootBundle.loadString('lib/assets/content/content_$code.json');
      _texts[code] = (jsonDecode(json) as Map<String, dynamic>).cast();
    }
  }

  /// In the app's language, or in English while it isn't translated. Null
  /// when there is no such text.
  static String? find(String key) =>
      _in(LanguageService.current.languageCode, key) ??
      _in('en', key) ??
      _in('fr', key);

  /// In French, whatever the app's language: what is written on the
  /// packagings, and typed by the reviewers.
  static String? inFrench(String key) => _in('fr', key);

  /// The French texts whose key starts with [prefix].
  static Iterable<MapEntry<String, String>> frenchOf(String prefix) =>
      (_texts['fr'] ?? const {})
          .entries
          .where((text) => text.key.startsWith(prefix));

  /// An empty text is one not translated yet.
  static String? _in(String code, String key) {
    final text = _texts[code]?[key];
    return text == null || text.isEmpty ? null : text;
  }
}
