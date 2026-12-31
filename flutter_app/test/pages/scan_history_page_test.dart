import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:vegan_app/helpers/database_helper.dart';
import 'package:vegan_app/helpers/preference_helper.dart';
import 'package:vegan_app/l10n/l10n.dart';
import 'package:vegan_app/pages/app_pages/Scan/scan_history_page.dart';
import 'package:vegan_app/widgets/scaner/product_details_sheet.dart';

const _vegan = '3770016570121';
const _notVegan = '3770016570138';

Map<String, Object?> _row(String code, String name, String brand,
        {String status = 'V'}) =>
    {
      'code': code,
      'name': name,
      'brand_id': null,
      'brand': brand,
      'status': status,
      'biodynamie': null,
      'problem': null,
      'has_non_vegan_old_receipe': 0,
      'product_type': 'FOOD',
    };

final _products = [
  _row(_vegan, 'Barre', 'KitKat'),
  _row(_notVegan, 'Fromage', 'Bio Soleil', status: 'R'),
];

/// The database, seen from its plugin: no brands table.
Future<Object?> _sqflite(MethodCall call) async {
  if (call.method == 'openDatabase') return {'id': 1};
  // Asked by the cache of the pictures
  if (call.method == 'getDatabasesPath') return Directory.systemTemp.path;
  if (call.method != 'query') return null;
  final arguments = call.arguments as Map;
  final sql = arguments['sql'] as String;
  final rows = sql.startsWith('PRAGMA')
      ? [
          {'name': 'product_type'}
        ]
      : [
          for (final product in _products)
            if (sql.contains('FROM products') &&
                product['code'] == (arguments['arguments'] as List).first)
              product
        ];
  return {
    'columns': rows.isEmpty ? <String>[] : rows.first.keys.toList(),
    'rows': [for (final row in rows) row.values.toList()],
  };
}

/// The database was opened outside of the test's clock: what waits for it only
/// moves on with real time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    dotenv.testLoad(fileInput: 'X=1');
    await initializeDateFormatting('fr');
    final directory = Directory.systemTemp.createTempSync();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => directory.path);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.tekartik.sqflite'), _sqflite);
    databaseFactory = databaseFactorySqflitePlugin;
    await DatabaseHelper.instance.brandTree;
    directory.deleteSync(recursive: true);
  });

  testWidgets('a product opens its details, completed from the API',
      (tester) async {
    final history = [
      {
        'barcode': _vegan,
        'timestamp': DateTime(2026, 12, 1).toIso8601String(),
        'nutriscore': 'd',
        'ecoscore': 'e',
      },
      {
        'barcode': _notVegan,
        'timestamp': DateTime(2026, 12, 1).toIso8601String(),
      },
    ];
    SharedPreferences.setMockInitialValues(
        {'scan_history': json.encode(history)});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ScanHistoryPage(scanHistory: history),
      ),
    ));
    await _settle(tester);
    expect(find.text('À éviter'), findsOneWidget);
    // Nothing more to say about the other product
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('Fromage'));
    await _settle(tester);
    expect(find.byType(ProductDetailsSheet), findsNothing);

    await http.runWithClient(() async {
      await tester.tap(find.text('Barre'));
      await _settle(tester);
    },
        () => MockClient((_) async => http.Response(
            json.encode({
              'id': 1,
              'ean': _vegan,
              'name': 'Barre',
              'brand': {'id': 1, 'name': 'KitKat'},
              'status': 'VEGAN',
              'state': 'PUBLISHED',
              'biodynamic': false,
              'product_type': 'FOOD',
              'brand_answer': 'a.webp',
            }),
            200)));
    expect(find.text('Marque à éviter'), findsOneWidget);
    expect(find.text('Réponse de la marque'), findsOneWidget);

    // Looking back at a product doesn't use a free reveal of the scores
    expect(await PreferencesHelper.isScoreRevealed(_vegan), isFalse);
    final sheet = find.byType(ProductDetailsSheet);
    expect(find.descendant(of: sheet, matching: find.text('Débloquer')),
        findsOneWidget);

    final disable =
        find.descendant(of: sheet, matching: find.byType(TextButton));
    await tester.ensureVisible(disable);
    await tester.tap(disable);
    await _settle(tester);
    expect(sheet, findsNothing);
    expect(find.text('Débloquer'), findsNothing);
    expect(await PreferencesHelper.getShowScoresPref(), isFalse);
    // The cache of the pictures cleans up later
    await tester.pump(const Duration(seconds: 10));
  });
}
