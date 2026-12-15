import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vegan_app/widgets/auth/consent_checkbox.dart';
import 'package:vegan_app/widgets/auth/terms_sheet.dart';
import 'package:vegan_app/widgets/shared/sheet_option_tile.dart';

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  testWidgets('unticked by default, ticked by tapping its label',
      (tester) async {
    var value = false;
    await tester.pumpWidget(_app(StatefulBuilder(
      builder: (context, setState) => ConsentCheckbox(
        value: value,
        onChanged: (v) => setState(() => value = v),
        label: const [ConsentText('Recevoir des nouvelles de 321 Vegan')],
        detail: 'Facultatif',
      ),
    )));
    expect(find.byIcon(Icons.check), findsNothing);

    await tester.tap(find.text('Facultatif'));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('its links are released with it', (tester) async {
    await tester.pumpWidget(_app(const ConsentCheckbox(
      value: false,
      onChanged: null,
      label: [
        ConsentText("J'accepte les "),
        ConsentText("conditions d'utilisation", url: 'https://321vegan.fr/cgu'),
      ],
    )));
    await tester.pumpWidget(_app(const SizedBox()));
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled while sending', (tester) async {
    await tester.pumpWidget(_app(const ConsentCheckbox(
      value: false,
      onChanged: null,
      label: [ConsentText('Recevoir des nouvelles')],
    )));
    await tester.tap(find.text('Recevoir des nouvelles'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('logged out, contributing asks for no terms', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(_app(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    expect(await TermsGate.ensureAccepted(context), isTrue);
    expect(find.byType(TermsSheet), findsNothing);
  });

  testWidgets('the sheet: the terms to read and the emails unticked',
      (tester) async {
    await tester.pumpWidget(_app(const SingleChildScrollView(
      child: TermsSheet(),
    )));
    expect(find.text('Nos conditions évoluent'), findsOneWidget);
    expect(find.widgetWithText(SheetOptionTile, "Conditions d'utilisation"),
        findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.text("J'accepte"), findsOneWidget);
    expect(find.text('Plus tard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
