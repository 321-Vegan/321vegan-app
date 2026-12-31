import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upgrader/upgrader.dart';
import 'package:vegan_app/helpers/time_counter/time_counter.dart';
import 'package:vegan_app/l10n/content_texts.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/models/badge.dart' as app;
import 'package:vegan_app/models/product_of_interest.dart';
import 'package:vegan_app/models/restaurants/restaurant.dart';
import 'package:vegan_app/models/scan_result.dart';
import 'package:vegan_app/services/language_service.dart';
import 'package:vegan_app/widgets/restaurants/restaurant_labels.dart';
import 'package:vegan_app/widgets/scaner/card_product.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';
import 'package:vegan_app/widgets/scaner/unknown_product_info_card.dart';
import 'package:vegan_app/widgets/settings/language_button.dart';
import 'package:vegan_app/widgets/shared/update_dialog.dart';
import 'package:vegan_app/widgets/vegandex/vegandex_product_card.dart';
import 'package:vegan_app/widgets/veganuary/veganuary_translation_notice.dart';

/// [child] in an app that follows [LanguageService], like main.dart.
Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(1170, 2532),
    builder: (_, __) => ValueListenableBuilder(
      valueListenable: LanguageService.locale,
      builder: (_, locale, __) => MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [
          LanguageService.french,
          LanguageService.english,
        ],
        home: Scaffold(body: child),
      ),
    ),
  ));
}

const _rejected = ScanResult(
  code: '3770016570121',
  name: '',
  brand: '',
  status: ScanStatus.notVegan,
  problem: 'Lait, Œuf',
);

/// A store with a newer version than the installed one.
class _NewVersionStore extends UpgraderStore {
  @override
  Future<UpgraderVersionInfo> getVersionInfo({
    required state,
    required installedVersion,
    required country,
    required language,
  }) async =>
      UpgraderVersionInfo(
        installedVersion: installedVersion,
        appStoreVersion: Upgrader.parseVersion('9.8.7', 'test', false),
        appStoreListingURL: 'https://321vegan.fr',
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ContentTexts.load);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LanguageService.locale.value = LanguageService.english;
  });
  tearDown(() {
    LanguageService.locale.value = LanguageService.french;
  });

  testWidgets('a scan result, and its switch to French on screen',
      (tester) async {
    await _pump(tester, const RejectedProductInfoCard(productInfo: _rejected));
    expect(find.text('Unknown product'), findsOneWidget);
    expect(find.text('Unknown brand'), findsOneWidget);
    expect(
        find.text('Not vegan: Milk, Egg', findRichText: true), findsOneWidget);
    expect(find.semantics.byLabel('Not vegan: Milk, Egg'), findsOne);

    LanguageService.locale.value = LanguageService.french;
    await tester.pumpAndSettle();
    expect(find.text('Produit inconnu'), findsOneWidget);
    expect(find.text('Non-végane : Lait, Œuf', findRichText: true),
        findsOneWidget);
  });

  testWidgets('a product not in the database', (tester) async {
    await _pump(
      tester,
      UnknownProductInfoCard(
        productInfo: const ScanResult(
          code: '3770016570121',
          name: '3770016570121',
          brand: '',
          status: ScanStatus.unknown,
        ),
        onSendInfo: () {},
      ),
    );
    expect(find.text('Product not listed'), findsOneWidget);
    expect(find.text('Send the product'), findsOneWidget);
  });

  testWidgets('a brand to avoid', (tester) async {
    await _pump(
      tester,
      const ProductDetailsSheet(
        details: ProductDetails(ScanResult(
          code: '3770016570121',
          name: 'Bar',
          brand: 'Nestlé',
          status: ScanStatus.vegan,
        )),
      ),
    );
    expect(find.text('Brand to avoid'), findsOneWidget);
    expect(find.text('Part of the Nestlé group'), findsOneWidget);
    expect(
        find.textContaining('Amnesty International accused Nestlé',
            findRichText: true),
        findsOneWidget);
  });

  testWidgets("the course's tab says it is not translated yet", (tester) async {
    await _pump(tester, const VeganuaryTranslationNotice());
    expect(find.text("The 321 Vegan Journey isn't available in English yet"),
        findsOneWidget);
    expect(find.text('Continue in French'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the flag in the settings changes the language', (tester) async {
    await LanguageService.choose(AppLanguage.english);
    await _pump(tester, const Center(child: LanguageButton()));
    expect(find.text('🇬🇧'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Language: English'));
    await tester.pumpAndSettle();
    expect(find.text('Automatic'), findsOneWidget);
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Langue : Français'), findsOneWidget);
    expect(find.text('🇫🇷'), findsOneWidget);
    expect(LanguageService.isEnglish, isFalse);
  });

  for (final (language, title) in [
    (LanguageService.english, 'in English'),
    (LanguageService.french, 'in French'),
  ]) {
    testWidgets('the update dialog shows the new version, $title',
        (tester) async {
      LanguageService.locale.value = language;
      const channel = MethodChannel('dev.fluttercommunity.plus/package_info');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
          channel,
          (_) async => {
                'appName': '321 Vegan',
                'packageName': 'test',
                'version': '1.0.0',
                'buildNumber': '1',
              });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final upgrader = Upgrader(
        upgraderOS: MockUpgraderOS(ios: true),
        storeController: UpgraderStoreController(oniOS: _NewVersionStore.new),
      );
      await tester.runAsync(upgrader.initialize);
      await _pump(tester,
          CustomUpgradeAlert(upgrader: upgrader, child: const Text('')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.updateTitle), findsOneWidget);
      expect(find.text('v9.8.7'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      upgrader.dispose();
    });
  }

  test('badges are read in the language of the app', () {
    app.Badge legend() =>
        app.Badges.all.firstWhere((badge) => badge.name == l10n.badgeLegend);
    expect(legend().spokenLabel(isUnlocked: false),
        startsWith('Legend, locked. '));
    expect(legend().spokenLabel(isUnlocked: true),
        startsWith('Legend, unlocked. '));

    LanguageService.locale.value = LanguageService.french;
    expect(legend().spokenLabel(isUnlocked: false),
        startsWith('Légende, verrouillé. '));
    expect(legend().spokenLabel(isUnlocked: true),
        startsWith('Légende, débloqué. '));
  });

  testWidgets('a Vegandex product says whether it is found', (tester) async {
    dotenv.testLoad(fileInput: 'X=1');
    final product = ProductOfInterest.fromJson(
        {'name': 'Oat drink', 'brand_name': 'Oatly'});
    await _pump(
      tester,
      Row(children: [
        for (final collected in [true, false])
          SizedBox(
            width: 180,
            height: 300,
            child: VegandexProductCard(product: product, collected: collected),
          ),
      ]),
    );
    expect(find.bySemanticsLabel(RegExp(r'Oatly, found')), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp(r'Oatly, not found yet')), findsOneWidget);

    LanguageService.locale.value = LanguageService.french;
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(r'Oatly, trouvé')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Oatly, pas encore trouvé')),
        findsOneWidget);
  });

  test('days, hours and prices follow the language', () {
    // A saturday, closed until monday
    final now = DateTime(2026, 12, 26, 15);
    const slots = [OpeningSlot(day: 0, open: '12:00', close: '14:30')];
    expect(OpeningState.of(slots, now)!.detail, 'opens Monday at 12:00');
    expect(plantMilkSurchargeText(0.5), 'Plant-based milk: +€0.50');
    expect(RestaurantTags.label('bakery'), 'Bakery');
    expect(const TimeBreakdown(years: 2, months: 1, days: 3).spoken,
        '2 years, 1 month and 3 days');

    LanguageService.locale.value = LanguageService.french;
    expect(OpeningState.of(slots, now)!.detail, 'ouvre lundi à 12:00');
    expect(plantMilkSurchargeText(0.5), 'Lait végétal : +0,50 €');
    expect(RestaurantTags.label('bakery'), 'Boulangerie');
    expect(const TimeBreakdown(years: 2, months: 1, days: 3).spoken,
        '2 ans, 1 mois et 3 jours');
  });
}
