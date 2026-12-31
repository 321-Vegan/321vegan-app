import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/boycott_data.dart';
import 'package:vegan_app/models/brand_tree.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/widgets/scaner/boycott_reason.dart';
import 'package:vegan_app/widgets/scaner/brand_graph.dart';
import 'package:vegan_app/widgets/scaner/card_product.dart';
import 'package:vegan_app/widgets/scaner/pending_product_info_card.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';
import 'package:vegan_app/widgets/scaner/product_rating_pill.dart';
import 'package:vegan_app/widgets/scaner/vegan_product_info_card.dart';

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
      home: Scaffold(body: Align(alignment: Alignment.topCenter, child: child)),
    ),
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);

  final tree = BrandTree.fromRows(const [
    {'id': 1, 'name': 'Nestlé', 'parent_id': null},
    {'id': 2, 'name': 'KitKat', 'parent_id': 1},
    {'id': 3, 'name': 'Maggi', 'parent_id': 1},
  ]);
  ScanResult product({
    ScanStatus status = ScanStatus.vegan,
    String brand = 'KitKat, Nestlé',
    String? answer,
    bool biodynamic = false,
    String type = 'COSMETIC',
  }) =>
      ScanResult(
        code: '3770016570121',
        name: 'Barre',
        brand: brand,
        brandGroup: tree.groupOf(name: brand.split(',').first),
        status: status,
        brandAnswer: answer,
        biodynamic: biodynamic,
        productType: type,
      );

  Widget opener(ScanResult product,
          {ValueNotifier<ProductDetails>? details, VoidCallback? onDisabled}) =>
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showProductDetailsSheet(
            context,
            details: details ??
                ValueNotifier(
                    ProductDetails(product, rating: (average: 4.2, count: 3))),
            loadGroup: (group) async =>
                (members: tree.membersOf(group.root), products: <int, int>{}),
            onScoresDisable: () => onDisabled?.call(),
          ),
          child: const Text('Ouvrir'),
        ),
      );

  testWidgets('the whole card opens the details', (tester) async {
    var opened = 0;
    await _pump(
        tester,
        VeganProductInfoCard(
            productInfo: product(),
            ratingAverage: 4.2,
            ratingCount: 3,
            onDetails: () => opened++));
    expect(find.text('À éviter'), findsOneWidget);
    for (final text in ['Barre', 'À éviter', '3 avis', 'Végane']) {
      await tester.tap(find.text(text));
    }
    expect(opened, 4);
    tester.semantics.tap(find.semantics.byLabel('Voir tous les détails'));
    expect(opened, 5);
  });

  testWidgets('the button says when the brand replied', (tester) async {
    for (final status in [
      ScanStatus.vegan,
      ScanStatus.notVegan,
      ScanStatus.pending
    ]) {
      final replied = product(status: status, answer: 'a.webp');
      await _pump(
          tester,
          switch (status) {
            ScanStatus.vegan =>
              VeganProductInfoCard(productInfo: replied, onDetails: () {}),
            ScanStatus.pending =>
              PendingProductInfoCard(productInfo: replied, onDetails: () {}),
            _ =>
              RejectedProductInfoCard(productInfo: replied, onDetails: () {}),
          });
      expect(find.text('Réponse de la marque et détails'), findsOneWidget);
    }
  });

  testWidgets('the sources of a brand to avoid', (tester) async {
    final match = BoycottData.findBrand('Nestlé')!;
    await _pump(
        tester, SingleChildScrollView(child: BoycottReason(match: match)));
    for (final (i, url) in match.sources.indexed) {
      final link = find.semantics
          .byLabel('Source ${i + 1}, ${BoycottReason.siteOf(url)}');
      expect(link, isSemantics(isLink: true, hasTapAction: true));
      expect(link.evaluate().single.rect.height, greaterThanOrEqualTo(40));
    }
  });

  testWidgets('no button when there is nothing more to say', (tester) async {
    Widget card(ScanResult product) =>
        RejectedProductInfoCard(productInfo: product, onDetails: () {});
    final button = find.text('Voir tous les détails');
    await _pump(tester,
        card(product(status: ScanStatus.notVegan, brand: 'Bio Soleil')));
    expect(button, findsNothing);
    await _pump(tester, card(product(status: ScanStatus.notVegan)));
    expect(button, findsOneWidget);
    // Not vegan: nothing to buy, so nothing to avoid
    expect(find.text('À éviter'), findsNothing);
  });

  test('what there is to say', () {
    expect(ProductDetails(product()).avoid, isNotNull);
    expect(ProductDetails(product(), showBoycott: false).avoid, isNull);
    expect(ProductDetails(product(status: ScanStatus.notVegan)).avoid, isNull);
    expect(ProductDetails(product(biodynamic: true)).isRated, isFalse);
    expect(ProductDetails(product()).hasScores, isFalse);
    expect(ProductDetails(product(type: 'FOOD')).hasScores, isTrue);
    expect(ProductDetails(product(type: 'FOOD'), showScores: false).hasScores,
        isFalse);
    expect(
        ProductDetails(product(
                status: ScanStatus.pending, brand: 'Bio Soleil', answer: 'a'))
            .isEmpty,
        isFalse);
  });

  testWidgets('the sheet has every section, or only those needed',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'scan_history': json.encode([
        {'barcode': '3770016570121', 'nutriscore': 'd', 'ecoscore': 'e'},
      ]),
    });
    var disabled = 0;
    await _pump(
        tester, opener(product(type: 'FOOD'), onDisabled: () => disabled++));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Voir les avis et noter'), findsOneWidget);
    expect(find.text('Marque à éviter'), findsOneWidget);
    expect(find.text('Groupe Nestlé · 2 marques'), findsOneWidget);
    expect(find.text('Maggi'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Groupe Nestlé · 2 marques')).dy,
        lessThan(tester.getTopLeft(find.text('Marque à éviter')).dy));
    expect(find.text('Réponse de la marque'), findsNothing);
    expect(find.semantics.byLabel('Nutri-Score D, Green-Score E'), findsOne);
    final disable = find.descendant(
        of: find.byType(ProductDetailsSheet),
        matching: find.byType(TextButton));
    await tester.ensureVisible(disable);
    await tester.tap(disable);
    await tester.pumpAndSettle();
    expect(disabled, 1);
    expect(find.byType(ProductDetailsSheet), findsNothing);

    await _pump(
        tester, opener(product(status: ScanStatus.notVegan, type: 'FOOD')));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Groupe Nestlé · 2 marques'), findsOneWidget);
    expect(find.text('Marque à éviter'), findsNothing);
    expect(find.text('Nutri-Score et Green-Score'), findsNothing);
    expect(find.text('Voir les avis et noter'), findsNothing);
  });

  testWidgets('the rating and the reply arriving once the sheet is open',
      (tester) async {
    final details = ValueNotifier(ProductDetails(product()));
    await _pump(tester, opener(product(), details: details));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Noter ce produit'), findsOneWidget);
    expect(find.text('Réponse de la marque'), findsNothing);

    details.value = ProductDetails(product(answer: 'a.webp'),
        rating: (average: 4.2, count: 3));
    await tester.pump();
    expect(find.text('Voir les avis et noter'), findsOneWidget);
    expect(find.text('Réponse de la marque'), findsOneWidget);
  });

  testWidgets('a group known only once the sheet is open', (tester) async {
    final details = ValueNotifier(ProductDetails(product(brand: 'Bio Soleil')));
    await _pump(tester, opener(product(), details: details));
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.byType(BrandGraph), findsNothing);

    // The API corrected the brand
    details.value = ProductDetails(product());
    await tester.pumpAndSettle();
    expect(find.text('Maggi'), findsOneWidget);
  });

  testWidgets('the rating of a product', (tester) async {
    Widget pill(double average, int count) =>
        ProductRatingPill(average: average, count: count);
    await _pump(tester, pill(4.25, 3));
    expect(find.semantics.byLabel('4,3 sur 5, 3 avis'), findsOne);
    await _pump(tester, pill(0, 0));
    expect(find.semantics.byLabel('Pas encore de note'), findsOne);
  });
}
