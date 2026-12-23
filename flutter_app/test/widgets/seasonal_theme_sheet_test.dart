import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/helpers/theme_helper.dart';
import 'package:vegan_app/models/seasonal_theme.dart';
import 'package:vegan_app/widgets/theme/seasonal_theme_sheet.dart';

void main() {
  for (final season in [
    Season.spring,
    Season.summer,
    Season.autumn,
    Season.winter,
  ]) {
    testWidgets('SeasonalThemeSheet: ${season.name}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final theme = ThemeHelper.getThemeBySeason(season);

      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(1170, 2532),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SeasonalThemeSheet(theme: theme),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(seconds: 2));

      expect(tester.takeException(), isNull);
      expect(find.textContaining('thème ${theme.name}'), findsWidgets);
      expect(find.text('Plus tard'), findsOneWidget);
    });
  }
}
