import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/services/veganuary_launch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Locale system(List<String> codes) => LanguageService.resolve(
      AppLanguage.system, [for (final code in codes) Locale(code)]);

  tearDown(() {
    LanguageService.locale.value = LanguageService.french;
    VeganuaryLaunch.inFrench.value = false;
  });

  test('a phone in French gets French, any other one English', () {
    expect(system(['fr', 'en']), LanguageService.french);
    expect(system(['en', 'fr']), LanguageService.english);
    expect(system(['de']), LanguageService.english);
    expect(system([]), LanguageService.english);
  });

  test("a language the app doesn't have: the phone's next one", () {
    expect(system(['br', 'fr', 'en']), LanguageService.french);
    expect(system(['de', 'en', 'fr']), LanguageService.english);
  });

  test('Italian only when it is turned on', () async {
    expect(system(['it', 'fr']), LanguageService.french);
    expect(LanguageService.choices, isNot(contains(AppLanguage.italian)));
    // Chosen in a test build, then a build without it
    SharedPreferences.setMockInitialValues({'app_language': 'italian'});
    await LanguageService.init();
    expect(LanguageService.choice, AppLanguage.system);

    LanguageService.italianEnabled = true;
    addTearDown(() => LanguageService.italianEnabled = false);
    expect(system(['it', 'fr']), LanguageService.italian);
    expect(LanguageService.choices, contains(AppLanguage.italian));
    await LanguageService.init();
    expect(LanguageService.current, LanguageService.italian);
    expect(VeganuaryLaunch.awaitsTranslation, isTrue);
  });

  test('the setting wins over the phone, and is kept', () async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.init();
    await LanguageService.choose(AppLanguage.english);
    expect(LanguageService.isEnglish, isTrue);
    expect(l10n.statusVegan, 'Vegan');

    await LanguageService.choose(AppLanguage.french);
    expect(l10n.statusVegan, 'Végane');
    await LanguageService.init();
    expect(LanguageService.choice, AppLanguage.french);
  });

  test('the course waits for its translation, unless asked in French',
      () async {
    SharedPreferences.setMockInitialValues({});
    expect(VeganuaryLaunch.awaitsTranslation, isFalse);
    LanguageService.locale.value = LanguageService.english;
    expect(VeganuaryLaunch.awaitsTranslation, isTrue);
    await VeganuaryLaunch.continueInFrench();
    expect(VeganuaryLaunch.awaitsTranslation, isFalse);
  });
}
