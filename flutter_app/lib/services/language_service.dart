import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's choice in the settings.
enum AppLanguage {
  /// French if the phone is in French, English otherwise.
  system,
  french,
  english,
}

/// The app's language: French or English.
class LanguageService {
  LanguageService._();

  static const Locale french = Locale('fr', 'FR');

  /// British: dates as "27 December 2026", like in France.
  static const Locale english = Locale('en', 'GB');

  static const String _key = 'app_language';

  /// While the translation is under way, the app stays in French unless
  /// `ENGLISH_ENABLED=true` in .env (set in main.dart). To remove once every
  /// screen is translated.
  static bool englishEnabled = false;

  /// The language shown; changes with the setting or the phone's language.
  static final ValueNotifier<Locale> locale = ValueNotifier(french);
  static Locale get current => locale.value;
  static bool get isEnglish => current.languageCode == 'en';

  /// For `DateFormat` and `NumberFormat`.
  static String get formatLocale => current.toString();

  static AppLanguage _choice = AppLanguage.system;
  static AppLanguage get choice => _choice;

  static _PhoneLanguageObserver? _observer;

  /// Before the first frame, for it to be in the right language.
  static Future<void> init() async {
    await initializeDateFormatting();
    final prefs = await SharedPreferences.getInstance();
    _choice = AppLanguage.values.asNameMap()[prefs.getString(_key)] ??
        AppLanguage.system;
    if (_observer == null) {
      WidgetsBinding.instance.addObserver(_observer = _PhoneLanguageObserver());
    }
    _update();
  }

  static Future<void> choose(AppLanguage choice) async {
    _choice = choice;
    _update();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, choice.name);
  }

  static void _update() => locale.value = englishEnabled
      ? resolve(_choice, WidgetsBinding.instance.platformDispatcher.locales)
      : french;

  /// [AppLanguage.system]: the first of the [phone]'s languages the app has,
  /// English if it has none of them.
  @visibleForTesting
  static Locale resolve(AppLanguage choice, List<Locale> phone) =>
      switch (choice) {
        AppLanguage.french => french,
        AppLanguage.english => english,
        AppLanguage.system => phone
                    .map((locale) => locale.languageCode)
                    .firstWhere((code) => code == 'fr' || code == 'en',
                        orElse: () => 'en') ==
                'fr'
            ? french
            : english,
      };
}

class _PhoneLanguageObserver with WidgetsBindingObserver {
  @override
  void didChangeLocales(List<Locale>? locales) => LanguageService._update();
}
