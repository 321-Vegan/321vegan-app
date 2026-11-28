import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_recipe_unlocked.dart';

void main() {
  late int unlocked;
  late int done;

  Future<void> pumpOverlay(WidgetTester tester) {
    unlocked = 0;
    done = 0;
    return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: VeganuaryRecipeUnlocked(
          onUnlocked: () => unlocked++,
          onDone: () => done++,
        ),
      ),
    ));
  }

  testWidgets('plays to the end by itself', (tester) async {
    await pumpOverlay(tester);
    await tester.pumpAndSettle();
    expect((unlocked, done), (1, 1));
  });

  // A tap (a second one on "Suivant") used to stop it before its fade out,
  // the overlay left over the recipe
  testWidgets('a tap skips to the end', (tester) async {
    await pumpOverlay(tester);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(VeganuaryRecipeUnlocked));
    await tester.pumpAndSettle();
    expect((unlocked, done), (1, 1));
  });
}
