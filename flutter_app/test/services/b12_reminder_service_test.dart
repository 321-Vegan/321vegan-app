import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:vegan_app/models/b12_reminder_settings.dart';
import 'package:vegan_app/services/b12_reminder_service.dart';

void main() {
  // At 9:00 (the default), every other Monday from [start]
  B12ReminderSettings biweekly(DateTime start) => B12ReminderSettings(
        enabled: true,
        frequency: ReminderFrequency.biweekly,
        dayOfWeek: DateTime.monday,
        biweeklyStartDate: start,
      );

  group('B12ReminderService.biweeklyAnchor', () {
    DateTime anchor({DateTime? lastIntake, required DateTime now}) =>
        B12ReminderService.biweeklyAnchor(
          dayOfWeek: DateTime.monday,
          hour: 9,
          minute: 0,
          lastIntake: lastIntake,
          now: now,
        );

    test('two weeks after a dose taken on the reminder weekday', () {
      expect(
        anchor(lastIntake: DateTime(2026, 11, 30), now: DateTime(2026, 12, 2)),
        DateTime(2026, 12, 14),
      );
    });

    test('a dose taken early or late counts for the nearest weekday', () {
      // Saturday before, Wednesday after: Monday 30 November both times
      expect(
        anchor(lastIntake: DateTime(2026, 11, 28), now: DateTime(2026, 12, 2)),
        DateTime(2026, 12, 14),
      );
      expect(
        anchor(lastIntake: DateTime(2026, 12, 2), now: DateTime(2026, 12, 2)),
        DateTime(2026, 12, 14),
      );
      // Saturday 5 December: not on Monday the 7th, two days later
      expect(
        anchor(
            lastIntake: DateTime(2026, 12, 5), now: DateTime(2026, 12, 5, 20)),
        DateTime(2026, 12, 21),
      );
    });

    test('the next reminder slot without a recent dose', () {
      // From a Wednesday: next Monday
      expect(anchor(now: DateTime(2026, 12, 2, 10)), DateTime(2026, 12, 7));
      expect(
        anchor(lastIntake: DateTime(2026, 11, 2), now: DateTime(2026, 12, 2)),
        DateTime(2026, 12, 7),
      );
      // Overdue: its reminder (Monday 7th) has passed
      expect(
        anchor(
            lastIntake: DateTime(2026, 11, 25), now: DateTime(2026, 12, 8, 10)),
        DateTime(2026, 12, 14),
      );
      // On a Monday: today before 9:00, next week after
      expect(anchor(now: DateTime(2026, 12, 7, 8)), DateTime(2026, 12, 7));
      expect(anchor(now: DateTime(2026, 12, 7, 10)), DateTime(2026, 12, 14));
    });
  });

  group('B12ReminderService.biweeklyDates', () {
    test('every other week, never the week in between', () {
      // Cycle started Monday 30 November: on Tuesday 1 December, the next
      // one is on the 14th, not the 7th
      final dates = B12ReminderService.biweeklyDates(
        biweekly(DateTime(2026, 11, 30, 12)),
        now: DateTime(2026, 12, 1, 10),
      );
      expect(dates, hasLength(6));
      expect(dates.first, DateTime(2026, 12, 14, 9));
      for (var i = 1; i < dates.length; i++) {
        expect(
            B12ReminderService.calendarDaysBetween(dates[i - 1], dates[i]), 14);
      }
    });

    test('today on a reminder day, before its time', () {
      expect(
        B12ReminderService.biweeklyDates(biweekly(DateTime(2026, 11, 30)),
                now: DateTime(2026, 12, 14, 8), count: 1)
            .single,
        DateTime(2026, 12, 14, 9),
      );
    });

    test('two weeks later once today\'s dose is taken or its time passed', () {
      expect(
        B12ReminderService.biweeklyDates(biweekly(DateTime(2026, 11, 30)),
                now: DateTime(2026, 12, 14, 8), takenToday: true, count: 1)
            .single,
        DateTime(2026, 12, 28, 9),
      );
      expect(
        B12ReminderService.biweeklyDates(biweekly(DateTime(2026, 11, 30)),
                now: DateTime(2026, 12, 14, 10), count: 1)
            .single,
        DateTime(2026, 12, 28, 9),
      );
    });

    test('none before the start date', () {
      expect(
        B12ReminderService.biweeklyDates(biweekly(DateTime(2026, 12, 21, 12)),
                now: DateTime(2026, 12, 5, 20), count: 1)
            .single,
        DateTime(2026, 12, 21, 9),
      );
    });

    test('same weeks and same time across the March clock change', () {
      // Started in winter: the summer ones used to come a week late
      expect(
        B12ReminderService.biweeklyDates(biweekly(DateTime(2027, 3, 1)),
            now: DateTime(2027, 3, 2), count: 3),
        [
          DateTime(2027, 3, 15, 9),
          DateTime(2027, 3, 29, 9),
          DateTime(2027, 4, 12, 9),
        ],
      );
    });
  });

  group('B12ReminderService.isDueDay (biweekly)', () {
    test('on the weeks of the cycle only, from its start', () {
      final settings = biweekly(DateTime(2026, 11, 30, 12));
      expect(B12ReminderService.isDueDay(DateTime(2026, 11, 16), settings),
          isFalse);
      expect(B12ReminderService.isDueDay(DateTime(2026, 11, 30), settings),
          isTrue);
      expect(B12ReminderService.isDueDay(DateTime(2026, 12, 7), settings),
          isFalse);
      expect(B12ReminderService.isDueDay(DateTime(2026, 12, 14), settings),
          isTrue);
    });
  });

  group('B12ReminderService.getNextNotificationTime', () {
    test('biweekly without a start date: two weeks after the last dose',
        () async {
      // Set up from the settings sheet, which never set a start date: the
      // reminder used to come back one week after the dose
      final now = DateTime.now();
      final lastDose = DateTime(now.year, now.month, now.day - 2);
      SharedPreferences.setMockInitialValues({
        'b12_reminder_settings': jsonEncode(B12ReminderSettings(
          enabled: true,
          frequency: ReminderFrequency.biweekly,
          dayOfWeek: lastDose.weekday,
        ).toJson()),
        'b12_intake_history': [
          jsonEncode({
            'date': lastDose.toIso8601String().substring(0, 10),
            'frequency': 'biweekly',
          }),
        ],
      });

      expect(
        await B12ReminderService.getNextNotificationTime(),
        DateTime(lastDose.year, lastDose.month, lastDose.day + 14, 9),
      );
    });
  });

  group('B12ReminderService: the button of the reminder', () {
    // The day the button was pressed, read in each test (not once for the
    // group: a run across midnight would compare two days)
    DateTime today() {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    }

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('noted in the background, recorded once by the app', () async {
      SharedPreferences.setMockInitialValues({
        'b12_reminder_settings': jsonEncode(B12ReminderSettings(
          frequency: ReminderFrequency.weekly,
          dayOfWeek: DateTime.monday,
        ).toJson()),
      });

      await B12ReminderService.recordIntakeFromNotification();
      // The history is the app's alone
      expect(await B12ReminderService.getB12Intakes(), isEmpty);

      final revision = B12ReminderService.historyRevision.value;
      await B12ReminderService.applyNotificationIntakes();
      final intakes = await B12ReminderService.getB12Intakes();
      expect(intakes.map((intake) => intake.date), [today()]);
      expect(intakes.single.frequency, 'weekly');
      expect(B12ReminderService.historyRevision.value, revision + 1);

      // Nothing left to record
      await B12ReminderService.applyNotificationIntakes();
      expect(B12ReminderService.historyRevision.value, revision + 1);
    });

    test('a day already taken in the app stays as is', () async {
      final day = today().toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        'b12_intake_history': [
          jsonEncode({'date': day, 'frequency': 'daily'}),
        ],
      });

      await B12ReminderService.recordIntakeFromNotification();
      final revision = B12ReminderService.historyRevision.value;
      await B12ReminderService.applyNotificationIntakes();

      final intakes = await B12ReminderService.getB12Intakes();
      expect(intakes.map((intake) => intake.date), [today()]);
      expect(intakes.single.frequency, 'daily');
      expect(B12ReminderService.historyRevision.value, revision);
    });
  });
}
