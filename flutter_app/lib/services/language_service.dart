import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user's choice in the settings.
enum AppLanguage {
  /// The phone's language if the app has it, English otherwise.
  system(null),
  french(LanguageService.french),
  english(LanguageService.english),
  italian(LanguageService.italian);

  const AppLanguage(this.locale);

  final Locale? locale;
}

/// The app's language: French, English, or Italian once [italianEnabled].
class LanguageService {
  LanguageService._();

  static const Locale french = Locale('fr', 'FR');

  /// British: dates as "27 December 2026", like in France.
  static const Locale english = Locale('en', 'GB');

  static const Locale italian = Locale('it', 'IT');

  /// Italian is being translated: only offered in the test builds
  /// (`ITALIAN_ENABLED=true` in .env, set in main.dart).
  static bool italianEnabled = false;

  /// What the settings offer.
  static List<AppLanguage> get choices => [
        for (final language in AppLanguage.values)
          if (language != AppLanguage.italian || italianEnabled) language,
      ];

  static List<Locale> get supported => [
        for (final language in choices)
          if (language.locale case final locale?) locale,
      ];

  static const String _key = 'app_language';

  /// The language shown; changes with the setting or the phone's language.
  static final ValueNotifier<Locale> locale = ValueNotifier(french);
  static Locale get current => locale.value;
  static bool get isFrench => current.languageCode == 'fr';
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
    final saved = AppLanguage.values.asNameMap()[prefs.getString(_key)];
    _choice = choices.contains(saved) ? saved! : AppLanguage.system;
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

  static void _update() => locale.value =
      resolve(_choice, WidgetsBinding.instance.platformDispatcher.locales);

  /// [AppLanguage.system]: the first of the [phone]'s languages the app has,
  /// English if it has none of them.
  @visibleForTesting
  static Locale resolve(AppLanguage choice, List<Locale> phone) {
    if (choice.locale case final chosen?) return chosen;
    for (final wanted in phone) {
      for (final locale in supported) {
        if (locale.languageCode == wanted.languageCode) return locale;
      }
    }
    return english;
  }
}

class _PhoneLanguageObserver with WidgetsBindingObserver {
  @override
  void didChangeLocales(List<Locale>? locales) => LanguageService._update();
}
