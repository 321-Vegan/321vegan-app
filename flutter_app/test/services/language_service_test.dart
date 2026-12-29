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
    LanguageService.englishEnabled = false;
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

  test('the setting wins over the phone, and is kept', () async {
    SharedPreferences.setMockInitialValues({});
    LanguageService.englishEnabled = true;
    await LanguageService.init();
    await LanguageService.choose(AppLanguage.english);
    expect(LanguageService.isEnglish, isTrue);
    expect(l10n.statusVegan, 'Vegan');

    await LanguageService.choose(AppLanguage.french);
    expect(l10n.statusVegan, 'Végane');
    await LanguageService.init();
    expect(LanguageService.choice, AppLanguage.french);
  });

  test('always in French until the translation is enabled', () async {
    SharedPreferences.setMockInitialValues({'app_language': 'english'});
    await LanguageService.init();
    expect(LanguageService.isEnglish, isFalse);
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
