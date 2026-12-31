import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/models/e_number.dart';
import 'package:vegan_app/services/language_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);
  tearDown(() => LanguageService.locale.value = LanguageService.french);

  group('ENumberItem', () {
    test('fromJson creates correct ENumberItem', () {
      final json = {
        'alternative_names': ['E330', 'Citrate'],
        'e_number': 'E330',
        'state': 'vegan',
        'sources': [
          {
            'type': 'url',
            'value': 'https://fr.wikipedia.org/wiki/Acide_citrique'
          }
        ],
        'vegan_alternatives': ['Test alt']
      };

      final item = ENumberItem.fromJson(json);

      expect(item.alternativeNames, ['E330', 'Citrate']);
      expect(item.eNumber, 'E330');
      expect(item.state, 'vegan');
      expect(item.sources.length, 1);
      expect(item.sources[0], isA<Source>());
      expect(item.sources[0].type, 'url');
      expect(item.sources[0].value,
          'https://fr.wikipedia.org/wiki/Acide_citrique');
      expect(item.veganAlternatives, ['Test alt']);
    });

    test('fromJsonList creates a list of ENumberItem with all fields', () {
      final json = {
        'items': [
          {
            'alternative_names': ['E330'],
            'e_number': 'E330',
            'state': 'vegan',
            'sources': [
              {
                'type': 'url',
                'value': 'https://fr.wikipedia.org/wiki/Acide_citrique'
              }
            ],
            'vegan_alternatives': ['Acide malique']
          },
          {
            'alternative_names': ['E334'],
            'e_number': 'E334',
            'state': 'vegan',
            'sources': [
              {
                'type': 'url',
                'value': 'https://fr.wikipedia.org/wiki/Acide_tartrique'
              }
            ],
            'vegan_alternatives': ['Acide citrique']
          }
        ]
      };

      final items = ENumberItem.fromJsonList(json);

      expect(items.length, 2);

      expect(items[0].alternativeNames, ['E330']);
      expect(items[0].eNumber, 'E330');
      expect(items[0].state, 'vegan');
      expect(items[0].sources.length, 1);
      expect(items[0].sources[0].value,
          'https://fr.wikipedia.org/wiki/Acide_citrique');
      expect(items[0].veganAlternatives, ['Acide malique']);

      expect(items[1].alternativeNames, ['E334']);
      expect(items[1].eNumber, 'E334');
      expect(items[1].state, 'vegan');
      expect(items[1].sources.length, 1);
      expect(items[1].sources[0].value,
          'https://fr.wikipedia.org/wiki/Acide_tartrique');
      expect(items[1].veganAlternatives, ['Acide citrique']);
    });

    test('the name and the description follow the language', () {
      final caramel = ENumberItem.fromJson({
        'e_number': 'E150a',
        'alternative_names': [],
        'state': 'vegan',
        'sources': [],
        'vegan_alternatives': [],
      });
      expect(caramel.name, 'Caramel nature');
      expect(caramel.description, startsWith('Caramel ordinaire'));
      expect(caramel.matchesName('plain'), isFalse);

      LanguageService.locale.value = LanguageService.english;
      expect(caramel.name, 'Plain caramel');
      expect(caramel.description, startsWith('Plain caramel, made'));
      // Also found by what is written on a French packaging
      expect(caramel.matchesName('plain'), isTrue);
      expect(caramel.matchesName('nature'), isTrue);
    });
  });
}
