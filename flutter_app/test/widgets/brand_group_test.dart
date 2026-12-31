import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/brand_tree.dart';
import 'package:vegan_app/widgets/scaner/brand_graph.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(1170, 2532),
    builder: (_, __) => MaterialApp(
      locale: const Locale('fr'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  ));
}

void main() {
  final tree = BrandTree.fromRows([
    {'id': 100, 'name': "L'Oréal", 'parent_id': null},
    for (var i = 1; i <= 20; i++)
      {'id': i, 'name': 'Marque $i', 'parent_id': 100},
  ]);
  final group = tree.groupOf(brandId: 20)!;
  final products = {for (var i = 1; i <= 20; i++) i: 100 - i};

  testWidgets('the brands around the group, then all of them', (tester) async {
    await _pump(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: BrandGraph(
              members: tree.membersOf(group.root),
              products: products,
              scanned: group.brand,
            ),
          ),
        ));
    // The scanned one, though it has the fewest products
    expect(find.semantics.byLabel('Marque 20, 80 produits, Marque scannée'),
        findsOne);
    expect(find.semantics.byLabel('Marque 19, 81 produits'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Afficher 11 autres marques'));
    await tester.pump();
    expect(find.semantics.byLabel('Marque 19, 81 produits'), findsOne);
    expect(find.text('Deux doigts pour zoomer et se déplacer'), findsOne);
  });

  testWidgets('two fingers move and zoom, one scrolls the page',
      (tester) async {
    await _pump(
        tester,
        Scaffold(
          body: ListView(
            children: [
              BrandGraph(
                members: tree.membersOf(group.root),
                products: products,
                scanned: group.brand,
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ));
    final scroll =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    final brand = find.text("L'Oréal");
    final place = tester.getCenter(brand);
    final size = tester.getRect(brand).width;

    // Both fingers down before moving, then the same way
    Future<void> fingers(Offset first, Offset second) async {
      final a = await tester.startGesture(place - const Offset(40, 0));
      final b = await tester.startGesture(place + const Offset(40, 0));
      for (var i = 0; i < 10; i++) {
        await a.moveBy(first / 10);
        await b.moveBy(second / 10);
      }
      await a.up();
      await b.up();
      await tester.pump();
    }

    await fingers(const Offset(30, 60), const Offset(30, 60));
    expect(tester.getCenter(brand).dx, closeTo(place.dx + 30, 3));
    expect(tester.getCenter(brand).dy, closeTo(place.dy + 60, 3));
    expect(scroll.pixels, 0);

    await fingers(const Offset(-40, 0), const Offset(40, 0));
    expect(tester.getRect(brand).width, closeTo(size * 2, size * .1));
    expect(scroll.pixels, 0);

    // Never lost
    await fingers(const Offset(-3000, -3000), const Offset(-3000, -3000));
    expect(tester.getCenter(brand).dx, greaterThan(-1200));

    await tester.drag(find.byType(BrandGraph), const Offset(0, -100));
    await tester.pump();
    expect(scroll.pixels, greaterThan(50));
  });
}
