import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/widgets/shared/sheet_option_tile.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_step_views.dart';

void main() {
  testWidgets('the course done: a link to support the app', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: VeganuarySupportView()),
      ),
    ));
    expect(find.text('Le parcours vous a plu ?'), findsOneWidget);
    expect(find.widgetWithText(SheetOptionTile, 'Soutenir 321 Vegan'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('found again under the finish line', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: Center(child: VeganuarySupportLink())),
      ),
    ));
    await tester.tap(find.text('Soutenir 321 Vegan'));
    await tester.pumpAndSettle();
    expect(find.text('Le parcours vous a plu ?'), findsOneWidget);
    // Back to the path
    expect(find.byType(BackButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
