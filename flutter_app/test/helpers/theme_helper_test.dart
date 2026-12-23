import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/theme_helper.dart';
import 'package:vegan_app/models/seasonal_theme.dart';

void main() {
  group('ThemeHelper.seasonPeriodKey', () {
    test('one key per season, winter counted in the year it starts', () {
      expect(
          ThemeHelper.seasonPeriodKey(DateTime(2026, 12, 20)), 'autumn-2026');
      expect(
          ThemeHelper.seasonPeriodKey(DateTime(2026, 12, 21)), 'winter-2026');
      expect(ThemeHelper.seasonPeriodKey(DateTime(2027, 1, 15)), 'winter-2026');
      expect(ThemeHelper.seasonPeriodKey(DateTime(2027, 3, 19)), 'winter-2026');
      expect(ThemeHelper.seasonPeriodKey(DateTime(2027, 3, 20)), 'spring-2027');
      expect(ThemeHelper.seasonPeriodKey(DateTime(2027, 6, 21)), 'summer-2027');
      expect(
          ThemeHelper.seasonPeriodKey(DateTime(2027, 12, 21)), 'winter-2027');
    });

    test('getCurrentSeason takes a date', () {
      expect(
          ThemeHelper.getCurrentSeason(DateTime(2027, 9, 22)), Season.autumn);
    });
  });
}
