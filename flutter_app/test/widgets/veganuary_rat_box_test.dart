import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/models/veganuary/veganuary_rat.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_rat_box.dart';

void main() {
  late int revealed;

  Future<void> pumpBox(WidgetTester tester, int stage,
      {bool fewerAnimations = false}) {
    revealed = 0;
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: fewerAnimations),
          child: Center(
            child: VeganuaryRatBox(
              stage: stage,
              height: 200,
              onRevealed: () => revealed++,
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

  for (var stage = 0; stage < VeganuaryRat.boxStages; stage++) {
    testWidgets('day ${stage + 1}: ends on its box, revealed once',
        (tester) async {
      await pumpBox(tester, stage);
      if (stage > 0) {
        // Yesterday's box first, shaking
        expect(shown(tester), {VeganuaryRat.box(stage - 1)});
      }
      // Starts once the page has slid in
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(revealed, 1);
      expect(shown(tester), {VeganuaryRat.box(stage)});
    });
  }

  testWidgets('fewer animations: the box right away', (tester) async {
    await pumpBox(tester, 3, fewerAnimations: true);
    await tester.pump();
    expect(shown(tester), {VeganuaryRat.box(3)});
    // No vibration for an animation that didn't play
    expect(revealed, 0);
  });
}
