import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/slug.dart';
import 'package:vegan_app/pages/app_pages/Profile/product_review/problems.dart';

void main() {
  group('problemsFor', () {
    test('cosmetics have their own list', () {
      expect(problemsFor('COSMETIC'), contains('marque non cruelty free'));
      expect(problemsFor('COSMETIC'), isNot(contains('viande')));
    });

    test('food and household use the food list', () {
      expect(problemsFor('FOOD'), foodProblems);
      expect(problemsFor('HOUSEHOLD'), foodProblems);
    });
  });

  group('toggleProblem', () {
    test('adds the problem capitalized', () {
      expect(toggleProblem('', 'lait'), 'Lait');
      expect(toggleProblem('Lait', 'œuf'), 'Lait, Œuf');
    });

    test('removes it, typed with or without accents', () {
      expect(toggleProblem('Lait, Oeuf, Miel', 'œuf'), 'Lait, Miel');
      expect(toggleProblem('gelatine', 'gélatine'), '');
    });

    test('keeps what was typed by hand', () {
      expect(
        toggleProblem('Colorant E120 ; lait', 'miel'),
        'Colorant E120, lait, Miel',
      );
    });
  });

  test('hasProblem reads the text', () {
    expect(hasProblem('Arômes naturels, lait', 'arômes naturels'), isTrue);
    expect(hasProblem('Arômes naturels', 'arômes'), isFalse);
    expect(hasProblem('FORMULE VEGAN ?', 'formule vegan ?'), isTrue);
  });

  test('foldAccents', () {
    expect(foldAccents('Gélatine, Œuf'), 'gelatine, oeuf');
  });
}
