import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/veganuary/veganuary_rat.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_rat_parcel.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_rat_unlock.dart';

void main() {
  late int dressed;
  late int finished;

  Future<void> pumpRat(WidgetTester tester, int week,
      {bool fewerAnimations = false}) {
    dressed = 0;
    finished = 0;
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: fewerAnimations),
          child: Center(
            child: VeganuaryRatUnlock(
              week: week,
              height: 200,
              onDressed: () => dressed++,
              onFinished: () => finished++,
            ),
          ),
        ),
      ),
    ));
  }

  /// The images shown (not faded out), by asset name.
  Set<String> shown(WidgetTester tester) => {
        for (final element in find.byType(Image).evaluate())
          if ((element.findAncestorWidgetOfExactType<Opacity>()?.opacity ?? 1) >
              0)
            ((element.widget as Image).image as AssetImage).assetName,
      };

  for (var week = 1; week <= VeganuaryRat.stages; week++) {
    testWidgets('week $week: ends on its rat, dressed once', (tester) async {
      await pumpRat(tester, week);
      // Starts once the page has slid in
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 1500));
      // The badge's sheet waits for the end
      expect(finished, 0);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(dressed, 1);
      expect(finished, 1);
      expect(
        shown(tester),
        // The first week: out of its box, next to it. The next ones, its
        // parcel gone, the item on it
        week == 1
            ? {VeganuaryRat.openBox, VeganuaryRat.animatedRat}
            : {VeganuaryRat.image(week)},
      );
      expect(find.byType(VeganuaryStampedBox), findsNothing);
    });
  }

  testWidgets('a parcel: shaking with the stamps it got', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => const MaterialApp(
        home: Center(
          child: VeganuaryRatUnlock(week: 5, height: 200, stamps: 2),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 300));
    // A short week: two days before the last
    expect(
        tester
            .widget<VeganuaryStampedBox>(find.byType(VeganuaryStampedBox))
            .stamps,
        2);
    expect(find.image(AssetImage(VeganuaryRat.ratBefore(5))), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('fewer animations: the rat dressed right away', (tester) async {
    await pumpRat(tester, 3, fewerAnimations: true);
    await tester.pump();
    expect(shown(tester), {VeganuaryRat.image(3)});
    // No vibration for an animation that didn't play
    expect(dressed, 0);
    // The badge's sheet all the same
    expect(finished, 1);
  });
}
