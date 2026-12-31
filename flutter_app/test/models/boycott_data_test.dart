import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/widgets/scaner/boycott_reason.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);

  test('every number of a text has its source, and the reverse', () {
    // Each translation has the numbers of the French: translations_test.dart
    for (final brand in [
      for (final group in BoycottData.groups)
        (id: group.id, sources: group.sources),
      for (final other in BoycottData.others)
        (id: other.id, sources: other.sources),
    ]) {
      final text = ContentTexts.inFrench('brand.${brand.id}')!;
      final numbers = {
        for (final number in RegExp(r'\[(\d+)\]').allMatches(text))
          int.parse(number[1]!)
      };
      expect(numbers, {for (var i = 1; i <= brand.sources.length; i++) i},
          reason: brand.id);
    }
  });

  test('the site of a source', () {
    expect(BoycottReason.siteOf('https://www.theguardian.com/a/b'),
        'theguardian.com');
    expect(
        BoycottReason.siteOf(
            'https://web.archive.org/web/20230101/https://www.peta.org/a'),
        'peta.org');
    for (final group in BoycottData.groups) {
      for (final url in group.sources) {
        expect(BoycottReason.siteOf(url), contains('.'), reason: url);
      }
    }
  });
}
