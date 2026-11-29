import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/models/veganuary/veganuary_content.dart';
import 'package:vegan_app/models/veganuary/veganuary_progress.dart';
import 'package:vegan_app/pages/app_pages/Veganuary/veganuary_day_page.dart';

void main() {
  // Written for a later version of the app: a step of a kind this one
  // doesn't know, left out
  final week = VeganuaryWeek.fromRemoteJson({
    'number': 1,
    'title': 'Semaine 1',
    'days': [
      {
        'number': 1,
        'icon': 'info',
        'steps': [
          {'type': 'game'},
        ],
      },
    ],
  });

  Future<void> pumpDay(WidgetTester tester, VeganuaryProgress progress) {
    SharedPreferences.setMockInitialValues({});
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: VeganuaryDayPage(
          week: week,
          day: week.days.single,
          progress: progress,
        ),
      ),
    ));
  }

  testWidgets('a day of steps all unknown asks to update the app',
      (tester) async {
    await pumpDay(tester, const VeganuaryProgress());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text("Mettez l'app à jour"), findsOneWidget);
  });

  testWidgets('the same, done on another device', (tester) async {
    await pumpDay(
      tester,
      const VeganuaryProgress().withCompleted(1, now: DateTime(2026, 1, 1)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text("Mettez l'app à jour"), findsOneWidget);
  });
}
