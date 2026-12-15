import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/widgets/scaner/score_badge.dart';

void main() {
  testWidgets('the scores name Open Food Facts as their source',
      (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ScoreBadges(nutriscoreGrade: 'a', ecoscoreGrade: 'b'),
              ScoresSource(alignment: CrossAxisAlignment.end),
            ],
          ),
        ),
      ),
    ));
    expect(find.text('Source :\nOpen Food Facts'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Source :\nOpen Food Facts')).textAlign,
      TextAlign.end,
    );
    expect(tester.takeException(), isNull);
  });
}
