import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/helpers/time_counter/time_counter.dart';
import 'package:vegan_app/models/restaurants/restaurant.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/pages/app_pages/Profile/b12_history_sheet.dart';
import 'package:vegan_app/pages/app_pages/Scan/product_search_page.dart';
import 'package:vegan_app/services/b12_reminder_service.dart';
import 'package:vegan_app/widgets/badges/badges_grid.dart';
import 'package:vegan_app/widgets/homepage/vegan_counter.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_list_card.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_pin.dart';
import 'package:vegan_app/widgets/settings/settings_section.dart';
import 'package:vegan_app/widgets/scaner/card_product.dart';
import 'package:vegan_app/widgets/scaner/product_scores_section.dart';
import 'package:vegan_app/widgets/scaner/score_badge.dart';
import 'package:vegan_app/widgets/scaner/unknown_product_info_card.dart';
import 'package:vegan_app/widgets/scaner/vegan_product_info_card.dart';
import 'package:vegan_app/widgets/settings/settings_toggle_tile.dart';
import 'package:vegan_app/widgets/shared/app_bottom_nav.dart';
import 'package:vegan_app/widgets/shared/app_button.dart';
import 'package:vegan_app/widgets/shared/selectable_chip.dart';
import 'package:vegan_app/widgets/shared/square_icon_button.dart';
import 'package:vegan_app/widgets/shared/tag_chip.dart';
import 'package:vegan_app/widgets/shared/tap_area.dart';

/// What screen readers get: names, roles, states and announcements.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    ));
  }

  testWidgets('an icon button has a name and can be activated', (tester) async {
    var taps = 0;
    await pump(
      tester,
      // A builder: the factory sizes itself with ScreenUtil
      Builder(
        builder: (_) => SquareIconButton.action(
          label: 'Paramètres',
          icon: Icons.settings,
          onTap: () => taps++,
        ),
      ),
    );
    final button = find.bySemanticsLabel('Paramètres');
    expect(
      tester.getSemantics(button),
      isSemantics(
          label: 'Paramètres',
          isButton: true,
          isEnabled: true,
          hasTapAction: true),
    );
    tester.semantics.tap(find.semantics.byLabel('Paramètres'));
    expect(taps, 1);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('the bottom bar says the tab, its position and its state',
      (tester) async {
    int? tapped;
    await pump(
      tester,
      AppBottomNav(
        currentIndex: 0,
        badges: const {1: 2},
        onTap: (i) => tapped = i,
        items: const [
          AppBottomNavItem(icon: Icons.home, label: 'Accueil'),
          AppBottomNavItem(icon: Icons.map, label: 'Carte'),
        ],
      ),
    );
    final home = find.semantics.byLabel(RegExp('^Accueil, .*1.*2'));
    final map = find.semantics.byLabel(RegExp('^Carte, 2 à voir, .*2.*2'));
    expect(home, isSemantics(isButton: true, isSelected: true));
    expect(map, isSemantics(isButton: true, isSelected: false));
    tester.semantics.tap(map);
    expect(tapped, 1);
  });

  testWidgets('chips say they are buttons, and whether they are selected',
      (tester) async {
    await pump(
      tester,
      Column(
        children: [
          SelectableChip(label: 'Terrasse', selected: true, onTap: () {}),
          const SelectableChip(label: 'Wifi', selected: false, onTap: null),
          TagChip(label: 'À éviter', color: Colors.red, onTap: () {}),
        ],
      ),
    );
    expect(
      find.semantics.byLabel('Terrasse'),
      isSemantics(
          isButton: true,
          isSelected: true,
          isEnabled: true,
          hasTapAction: true),
    );
    expect(
      find.semantics.byLabel('Wifi'),
      isSemantics(isButton: true, isSelected: false, isEnabled: false),
    );
    expect(
      find.semantics.byLabel('À éviter'),
      isSemantics(isButton: true, hasTapAction: true),
    );
  });

  testWidgets('a loading button keeps its name', (tester) async {
    await pump(
      tester,
      AppButton(
        label: 'Envoyer',
        isLoading: true,
        backgroundColor: Colors.green,
        onPressed: () {},
      ),
    );
    expect(find.semantics.byLabel('Envoyer, en cours'), findsOne);
  });

  test('durations are a sentence, without the zeros', () {
    expect(const TimeBreakdown(years: 2, months: 4, days: 1).spoken,
        '2 ans, 4 mois et 1 jour');
    expect(const TimeBreakdown(years: 1, minutes: 12).spoken,
        '1 an et 12 minutes');
    expect(const TimeBreakdown(hours: 1).spoken, '1 heure');
    expect(const TimeBreakdown().spoken, "moins d'une minute");
  });

  testWidgets('the vegan counter is not read digit by digit', (tester) async {
    final now = DateTime.now();
    await pump(
      tester,
      // The test font is wider than the app's: the tiles would overflow
      FittedBox(
        child: SizedBox(
          width: 1000,
          child: VeganCounter(
              targetDate: DateTime(now.year - 10, now.month, now.day)),
        ),
      ),
    );
    expect(find.semantics.byLabel(RegExp('^Végane depuis 10 ans')), findsOne);
    expect(find.semantics.byLabel(RegExp(r'^\d$')), findsNothing);
  });

  testWidgets('badges, images only, have a name and a state', (tester) async {
    await pump(tester, const BadgesGrid());
    expect(
      find.semantics
          .byLabel('Débutante ou débutant, verrouillé. 10 produits envoyés'),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(find.semantics.byLabel('Badges'),
        isSemantics(isButton: true, isHeader: true));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  test('scores are spelled out', () {
    expect(ScoreBadges.semanticsLabel(l10n, 'a', 'a-plus'),
        'Nutri-Score A, Green-Score A plus');
    expect(ScoreBadges.semanticsLabel(l10n, 'e', null),
        'Nutri-Score E, Green-Score inconnu');
  });

  testWidgets('locked scores: the fake badges behind the blur are not read',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'scan_history': json.encode([
        {'barcode': '3770016570121', 'nutriscore': 'd', 'ecoscore': 'e'},
      ]),
    });
    var i = 0;
    while (await PreferencesHelper.useFreeScoreReveal('${i++}') != null) {}
    await pump(
      tester,
      const ProductScoresSection(barcode: '3770016570121', isSubscribed: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('Débloquer'), findsOneWidget);
    expect(
      find.semantics.byLabel('Débloquer les scores'),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(find.semantics.byLabel(RegExp('Score')), findsNothing);
  });

  testWidgets('the search says no count before it has searched',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pump(
      tester,
      const ProductSearchPage(initialCategory: ProductSearchCategory.aliment),
    );
    // Too short to be searched
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    expect(find.semantics.byLabel('Résultats'),
        isSemantics(isHeader: true, isLiveRegion: false));
  });

  group('scan result', () {
    testWidgets('is announced, verdict first, with its reason', (tester) async {
      await pump(
        tester,
        RejectedProductInfoCard(
          productInfo: const ScanResult(
            code: '3770016570121',
            name: 'Biscuits',
            brand: 'marque',
            status: ScanStatus.notVegan,
            problem: 'lait',
            brandAnswer: 'answer.webp',
          ),
          onDetails: () {},
        ),
      );
      expect(
        find.semantics.byLabel('Non-végane : lait. Biscuits, Marque'),
        isSemantics(isLiveRegion: true),
      );
      // Not repeated by the texts it sums up
      expect(find.semantics.byLabel('Biscuits'), findsNothing);
      expect(
        find.semantics.byLabel('Réponse de la marque et détails'),
        isSemantics(isButton: true, hasTapAction: true),
      );
    });

    testWidgets('on iOS, takes the focus once, and again if it changes',
        (tester) async {
      final focused = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
          SystemChannels.accessibility, (message) async {
        if ((message as Map)['type'] == 'focus') focused.add(message['nodeId']);
        return null;
      });
      Widget card(String name, {double? rating}) => VeganProductInfoCard(
            productInfo: ScanResult(
              code: '3770016570121',
              name: name,
              brand: 'marque',
              status: ScanStatus.vegan,
              productType: 'COSMETIC',
            ),
            ratingAverage: rating,
            ratingCount: rating == null ? null : 3,
          );
      final id = find.semantics.byLabel(RegExp('^Végane'));

      await pump(tester, card('Savon'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.semantics.byLabel('Végane. Savon, Marque'), findsOne);
      expect(focused, [id.evaluate().single.id]);

      // The rating arriving doesn't have it read again
      await pump(tester, card('Savon', rating: 4));
      await tester.pump(const Duration(seconds: 1));
      expect(focused, hasLength(1));

      await pump(tester, card('Savon doux'));
      await tester.pump(const Duration(seconds: 1));
      expect(focused, hasLength(2));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('on iOS, waits for the sheet over it to close', (tester) async {
      final focused = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
          SystemChannels.accessibility, (message) async {
        if ((message as Map)['type'] == 'focus') focused.add(message['nodeId']);
        return null;
      });
      await pump(
        tester,
        const RejectedProductInfoCard(
          productInfo: ScanResult(
            code: '3080216052885',
            name: '1664',
            brand: 'marque',
            status: ScanStatus.notVegan,
          ),
        ),
      );
      final context = tester.element(find.byType(RejectedProductInfoCard));
      showDialog<void>(context: context, builder: (_) => const Text('Trouvé'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(focused, isEmpty);

      Navigator.of(context).pop();
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      // "1664": a name, not a barcode
      final card = find.semantics.byLabel('Non-végane. 1664, Marque');
      expect(focused, [card.evaluate().single.id]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('includes the warnings shown above the card', (tester) async {
      await pump(
        tester,
        const VeganProductInfoCard(
          productInfo: ScanResult(
            code: '12345670',
            name: 'Biscuits',
            brand: '',
            status: ScanStatus.vegan,
            hasNonVeganOldRecipe: true,
            productType: 'COSMETIC',
          ),
        ),
      );
      expect(
        find.semantics.byLabel('Végane. Biscuits. '
            'Attention, ancienne recette non végane. '
            'Attention, ce code-barres peut correspondre à plusieurs '
            'produits'),
        isSemantics(isLiveRegion: true),
      );
    });

    testWidgets('of an unknown product leaves its button reachable',
        (tester) async {
      var sent = 0;
      await pump(
        tester,
        UnknownProductInfoCard(
          productInfo: const ScanResult(
            code: '3770016570121',
            // As ProductInfoHelper gives it: the barcode for a name
            name: '3770016570121',
            brand: '',
            status: ScanStatus.unknown,
          ),
          onSendInfo: () => sent++,
        ),
      );
      expect(
        find.semantics.byLabel('Produit non-référencé'),
        isSemantics(isLiveRegion: true),
      );
      tester.semantics.tap(find.semantics.byLabel('Envoyer le produit'));
      expect(sent, 1);
    });
  });

  group('a tappable zone', () {
    testWidgets('is a button, with its texts in one go', (tester) async {
      var taps = 0;
      await pump(
        tester,
        TapArea(
          onTap: () => taps++,
          child: const Column(children: [Text('Lapin'), Text('Marque')]),
        ),
      );
      final node = find.semantics.byLabel('Lapin\nMarque');
      expect(node,
          isSemantics(isButton: true, isEnabled: true, hasTapAction: true));
      tester.semantics.tap(node);
      expect(taps, 1);
    });

    testWidgets('reads its label instead of its texts', (tester) async {
      var taps = 0;
      await pump(
        tester,
        TapArea.ink(
          onTap: () => taps++,
          label: 'Source 1',
          link: true,
          child: const Text('[1]'),
        ),
      );
      expect(find.semantics.byLabel('[1]'), findsNothing);
      final node = find.semantics.byLabel('Source 1');
      expect(node, isSemantics(isLink: true, isButton: false));
      tester.semantics.tap(node);
      expect(taps, 1);
    });

    testWidgets('is disabled, or plain text when there is nothing to tap',
        (tester) async {
      await pump(
        tester,
        const Column(children: [
          TapArea(onTap: null, child: Text('Mois suivant')),
          TapArea(onTap: null, isButton: false, child: Text('Avis')),
        ]),
      );
      expect(find.semantics.byLabel('Mois suivant'),
          isSemantics(isButton: true, hasEnabledState: true, isEnabled: false));
      expect(find.semantics.byLabel('Avis'),
          isSemantics(isButton: false, hasEnabledState: false));
    });

    testWidgets('keeps a button inside it reachable', (tester) async {
      final tapped = <String>[];
      await pump(
        tester,
        TapArea(
          onTap: () => tapped.add('card'),
          child: Row(children: [
            const Text('Sélection'),
            TextButton(
              onPressed: () => tapped.add('accept'),
              child: const Text('Accepter'),
            ),
          ]),
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('Accepter'));
      tester.semantics.tap(find.semantics.byLabel('Sélection'));
      expect(tapped, ['accept', 'card']);
    });
  });

  testWidgets('a row to reorder keeps its move actions', (tester) async {
    await pump(
      tester,
      ReorderableListView(
        buildDefaultDragHandles: false,
        onReorder: (_, __) {},
        children: [
          for (final name in ['Chez Lou', 'Le Potager'])
            Material(
              key: ValueKey(name),
              child: TapArea.ink(
                onTap: () {},
                container: false,
                child: Row(children: [
                  Text(name),
                  IconButton(
                    tooltip: 'Retirer',
                    icon: const Icon(Icons.close),
                    onPressed: () {},
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
    final data = tester.getSemantics(find.text('Chez Lou')).getSemanticsData();
    expect(data.label, 'Chez Lou');
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.customSemanticsActionIds, isNotEmpty);
    // Its own button stays apart
    expect(data.tooltip, isEmpty);
    expect(tester.getSemantics(find.byIcon(Icons.close).first),
        isSemantics(tooltip: 'Retirer', isButton: true));
  });

  testWidgets('a title in a list is a heading without the text below',
      (tester) async {
    await pump(
      tester,
      ListView(children: const [
        SettingsSection(title: 'Compte', children: [Text('Déconnexion')]),
      ]),
    );
    expect(find.semantics.byLabel('Compte'), isSemantics(isHeader: true));
    expect(find.semantics.byLabel('Déconnexion'), isSemantics(isHeader: false));
  });

  testWidgets('a place that cannot be opened is not a button', (tester) async {
    await pump(
      tester,
      const RestaurantListCard(
        restaurant: Restaurant(
          id: 1,
          name: 'Chez Lou',
          latitude: 48.85,
          longitude: 2.35,
          veganStatus: 'FULLY_VEGAN',
        ),
        badges: [],
        onTap: null,
      ),
    );
    expect(tester.getSemantics(find.text('Chez Lou')),
        isSemantics(isButton: false, hasEnabledState: false));
  });

  testWidgets('a setting is read with its switch', (tester) async {
    bool? changed;
    await pump(
      tester,
      SettingsToggleTile(
        title: 'Vibrations',
        value: true,
        onChanged: (value) => changed = value,
      ),
    );
    // The node the title and the switch are merged into
    final node = tester.getSemantics(find.text('Vibrations'));
    expect(
      node,
      isSemantics(
        label: 'Vibrations',
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    expect(changed, false);
  });

  testWidgets('a setting opening a page keeps its switch apart',
      (tester) async {
    final done = <String>[];
    await pump(
      tester,
      SettingsToggleTile(
        title: 'Rappels',
        value: false,
        onChanged: (_) => done.add('switch'),
        onTap: () => done.add('page'),
      ),
    );
    final nodes = find.semantics.byLabel('Rappels');
    expect(nodes, findsExactly(2));
    tester.semantics.tap(nodes.first);
    tester.semantics.tap(nodes.last);
    expect(done, ['page', 'switch']);
  });

  test('a map pin says what its colors and icons show', () {
    const restaurant = Restaurant(
      id: 1,
      name: 'Chez Lou',
      latitude: 48.85,
      longitude: 2.35,
      veganStatus: 'FULLY_VEGAN',
      isClosedNow: true,
    );
    expect(RestaurantPin.spokenLabel(restaurant, rating: 4.3),
        'Chez Lou, 100 % végane, noté 4,3 sur 5, fermé');
  });

  test('every avatar has a name', () {
    for (final avatar in kAvailableAvatars) {
      expect(avatarName(avatar), isNot(contains('.')));
      expect(avatarName(avatar), isNot(contains('cow')));
    }
    expect(avatarName('cochon.png'), 'Cochon');
  });

  testWidgets('the B12 calendar says each day and its mark', (tester) async {
    await initializeDateFormatting('fr_FR');
    SharedPreferences.setMockInitialValues({});
    await B12ReminderService.recordB12Intake();
    await pump(tester, const B12HistorySheet());
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(RegExp(r"aujourd'hui, B12 prise$")),
        isSemantics(isButton: true, hasTapAction: true));
    // Taken back: nothing was due, reminders are off
    await B12ReminderService.removeB12Intake(DateTime.now());
    await tester.pumpWidget(const SizedBox());
    await pump(tester, const B12HistorySheet());
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel(RegExp(r"aujourd'hui, pas de prise$")),
        findsOne);
    expect(find.semantics.byLabel('Mois précédent'),
        isSemantics(isButton: true, isEnabled: true));
    expect(find.semantics.byLabel('Mois suivant'),
        isSemantics(isButton: true, isEnabled: false));
  });
}
