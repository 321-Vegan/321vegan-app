import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/helpers/theme_helper.dart';
import 'package:vegan_app/models/seasonal_theme.dart';
import 'package:vegan_app/services/subscription_service.dart';
import 'package:vegan_app/widgets/shared/premium_badge.dart';
import 'package:vegan_app/widgets/theme/seasonal_theme_sheet.dart';
import 'package:vegan_app/widgets/theme/theme_selector_modal.dart';

const _shownKey = 'seasonal_theme_prompt_shown';

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _app(Widget home) => ScreenUtilInit(
      designSize: const Size(1170, 2532),
      builder: (_, __) => MaterialApp(home: home),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => SubscriptionService.updateBypass(false));

  for (final season in [
    Season.spring,
    Season.summer,
    Season.autumn,
    Season.winter,
  ]) {
    for (final subscribed in [false, true]) {
      testWidgets(
          'SeasonalThemeSheet: ${season.name}, '
          '${subscribed ? 'subscribed' : 'not subscribed'}', (tester) async {
        _phoneView(tester);
        await SubscriptionService.updateBypass(subscribed);
        final theme = ThemeHelper.getThemeBySeason(season);

        await tester.pumpWidget(_app(Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SeasonalThemeSheet(theme: theme),
          ),
        )));
        await tester.pump(const Duration(seconds: 2));

        expect(tester.takeException(), isNull);
        expect(
          find.text(subscribed
              ? 'Passer au thème ${theme.name}'
              : 'Voir le thème ${theme.name}'),
          findsOneWidget,
        );
        expect(find.byType(PremiumBadge),
            subscribed ? findsNothing : findsOneWidget);
        expect(find.text('Plus tard'), findsOneWidget);
      });
    }
  }

  group('SeasonalThemePrompt', () {
    final theme = ThemeHelper.getThemeBySeason(ThemeHelper.getCurrentSeason());

    /// The home of a test app, to show the prompt from.
    Future<BuildContext> pumpHome(WidgetTester tester) async {
      _phoneView(tester);
      late BuildContext home;
      await tester.pumpWidget(_app(Builder(builder: (context) {
        home = context;
        return const Scaffold();
      })));
      return home;
    }

    Future<String?> shownKey() async =>
        (await SharedPreferences.getInstance()).getString(_shownKey);

    testWidgets('shows once a season, then opens the theme selector',
        (tester) async {
      final home = await pumpHome(tester);

      final shown = SeasonalThemePrompt.showAtLaunch(home, canShow: () => true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SeasonalThemeSheet), findsOneWidget);
      expect(await shownKey(), ThemeHelper.seasonPeriodKey());

      await tester.tap(find.text('Voir le thème ${theme.name}'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SeasonalThemeSheet), findsNothing);
      expect(find.byType(ThemeSelectorModal), findsOneWidget);

      Navigator.of(home).pop();
      await tester.pump(const Duration(seconds: 1));
      expect(await shown, isTrue);

      // Done for this season
      expect(
        await SeasonalThemePrompt.showAtLaunch(home, canShow: () => true),
        isFalse,
      );
    });

    testWidgets('waits for a later launch when it cannot show', (tester) async {
      final home = await pumpHome(tester);

      expect(
        await SeasonalThemePrompt.showAtLaunch(home, canShow: () => false),
        isFalse,
      );
      expect(await shownKey(), isNull);
    });

    testWidgets('season done when its theme is already on', (tester) async {
      final home = await pumpHome(tester);
      await SubscriptionService.updateBypass(true);
      await ThemeHelper.saveAutoThemePreference(true);

      expect(
        await SeasonalThemePrompt.showAtLaunch(home, canShow: () => true),
        isFalse,
      );
      await tester.pump();
      expect(find.byType(SeasonalThemeSheet), findsNothing);
      expect(await shownKey(), ThemeHelper.seasonPeriodKey());
    });
  });
}
