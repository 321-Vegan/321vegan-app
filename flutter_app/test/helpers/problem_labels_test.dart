import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/problem_labels.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/services/language_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);
  tearDown(() => LanguageService.locale.value = LanguageService.french);

  String english(String problem) {
    LanguageService.locale.value = LanguageService.english;
    return problemLabel(problem);
  }

  test('in French, as typed', () {
    expect(problemLabel('Lait ; oeufs'), 'Lait ; oeufs');
  });

  test('in English, whatever the spelling and separators', () {
    expect(english('Lait, Œuf'), 'Milk, Egg');
    expect(english('lait ; oeufs'), 'milk, eggs');
    expect(english('Miel et gelatine'), 'Honey, gelatine');
    expect(english("Cire d’abeille"), 'Beeswax');
  });

  test('the other ways to type a reason', () {
    expect(english('Pas cruelty-free'), 'Not cruelty-free');
    expect(english('Poudre de lait, poissons'), 'Milk powder, fish');
  });

  test('additive codes and what is in brackets', () {
    expect(english('e120'), 'E120');
    expect(english('Carmins (e120)'), 'Carmine (E120)');
    expect(english('Arômes (réponse de la marque)'),
        "Flavourings (brand's reply)");
  });

  test('all in French when a part is unknown', () {
    expect(english('Lait, Compo changeante'), 'Lait, Compo changeante');
    expect(english(''), '');
  });
}
