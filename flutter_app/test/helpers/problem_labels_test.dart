import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/problem_labels.dart';

void main() {
  String english(String problem) => problemLabel(problem, english: true);

  test('in French, as typed', () {
    expect(problemLabel('Lait ; oeufs', english: false), 'Lait ; oeufs');
  });

  test('in English, whatever the spelling and separators', () {
    expect(english('Lait, Œuf'), 'Milk, Egg');
    expect(english('lait ; oeufs'), 'milk, eggs');
    expect(english('Miel et gelatine'), 'Honey, gelatine');
    expect(english("Cire d’abeille"), 'Beeswax');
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
