import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/veganuary/veganuary_rat.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_rat_parcel.dart';

void main() {
  late int revealed;

  Future<void> pumpParcel(WidgetTester tester, int stage,
      {int week = 2, bool fewerAnimations = false}) {
    revealed = 0;
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: fewerAnimations),
          child: Center(
            child: VeganuaryRatParcel(
              week: week,
              stage: stage,
              height: 200,
              onRevealed: () => revealed++,
            ),
          ),
        ),
      ),
    ));
  }

  VeganuaryStampedBox box(WidgetTester tester) =>
      tester.widget<VeganuaryStampedBox>(find.byType(VeganuaryStampedBox));

  for (var stage = 0; stage < VeganuaryRat.stamps; stage++) {
    testWidgets('day ${stage + 1}: a stamp more on the parcel, revealed once',
        (tester) async {
      await pumpParcel(tester, stage);
      expect(box(tester).stamps, stage + 1);
      // The first day, it arrives posted, its first stamp on it. The next
      // ones, the days before's on it, today's not yet
      expect(box(tester).landing, stage == 0 ? 1 : 0);
      // Starts once the page has slid in
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(revealed, 1);
      expect(box(tester).stamps, stage + 1);
      expect(box(tester).landing, 1);
      // The rat next to it as the first week left it
      expect(find.image(AssetImage(VeganuaryRat.closedBox)), findsOneWidget);
      expect(find.image(const AssetImage(VeganuaryRat.animatedRat)),
          findsOneWidget);
    });
  }

  testWidgets('the next weeks: the rat as the week before left it',
      (tester) async {
    for (var week = 3; week <= VeganuaryRat.stages; week++) {
      await pumpParcel(tester, 2, week: week, fewerAnimations: true);
      expect(
          find.image(AssetImage(VeganuaryRat.image(week - 1))), findsOneWidget);
    }
  });

  testWidgets('a longer week: no more stamps than there are', (tester) async {
    await pumpParcel(tester, VeganuaryRat.stamps + 2, fewerAnimations: true);
    expect(box(tester).stamps, VeganuaryRat.stamps);
  });

  testWidgets('fewer animations: the stamp on right away', (tester) async {
    await pumpParcel(tester, 3, fewerAnimations: true);
    await tester.pump();
    expect(box(tester).stamps, 4);
    expect(box(tester).landing, 1);
    // No vibration for an animation that didn't play
    expect(revealed, 0);
  });
}
