import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vegan_app/l10n/l10n.dart';
import '../models/b12_intake.dart';
import '../models/b12_reminder_settings.dart';
import 'analytics_service.dart';
import 'b12_sync_service.dart';
import 'language_service.dart';
import 'notification_service.dart';

class B12ReminderService {
  static const String _settingsKey = 'b12_reminder_settings';
  static const int _notificationId = 1000;
  static const int _secondDayNotificationId = 1001; // twiceWeekly's second day
  static const String _intakeHistoryKey = 'b12_intake_history';

  /// Biweekly: one-shot notifications 1100 to 1105, planned
  /// [_biweeklyPlanned] reminders (12 weeks) ahead and planned again at each
  /// launch, so they keep coming even if the app isn't opened in between.
  static const int _firstBiweeklyId = 1100;
  static const int _biweeklyPlanned = 6;

  /// First planned biweekly reminder: once past, planned again on resume.
  static const String _nextBiweeklyKey = 'b12_next_notification_date';

  static String get _title => l10n.b12PushTitle;
  /// iOS shows the "J'ai pris ma B12" button only once the notification is
  /// expanded with a long press, which few people know: the text says so.
  /// Android shows it right under the notification.
  static String get _body => defaultTargetPlatform == TargetPlatform.iOS
      ? l10n.b12PushBodyLongPress
      : l10n.b12PushBody;

  static final NotificationService _notificationService = NotificationService();

  /// Bumped whenever the locally stored intake history changes, so UI
  /// already on screen can reload. The main case is the post-login sync
  /// restoring the server-side history after the profile page has loaded.
  static final ValueNotifier<int> historyRevision = ValueNotifier(0);

  static void _notifyHistoryChanged() => historyRevision.value++;

  static Future<B12ReminderSettings> getSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsJson = prefs.getString(_settingsKey);

    if (settingsJson != null) {
      try {
        return B12ReminderSettings.fromJson(json.decode(settingsJson));
      } catch (e) {
        return B12ReminderSettings();
      }
    }

    return B12ReminderSettings();
  }

  static Future<void> saveSettings(B12ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, json.encode(settings.toJson()));
    // Streak/next-intake estimates depend on frequency: make UI recompute.
    _notifyHistoryChanged();
  }

  /// Adopts [frequency] as the reminder frequency when no settings were ever
  /// saved on this device, so estimates follow the rhythm the history was
  /// recorded under instead of the daily default. [lastIntake] anchors the
  /// day of week for weekly/biweekly rhythms. Reminders themselves stay
  /// disabled — only the rhythm is adopted.
  static Future<void> adoptFrequencyIfUnset(
      ReminderFrequency frequency, DateTime lastIntake) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_settingsKey) != null) return;
    await saveSettings(B12ReminderSettings(
      frequency: frequency,
      dayOfWeek: lastIntake.weekday,
      dayOfMonth: lastIntake.day.clamp(1, B12ReminderSettings.maxDayOfMonth),
    ));
  }

  /// Saves [requested] and schedules its reminders. Asks for the
  /// notification permission: call it from a user action only — automatic
  /// paths go through [reschedule] / [rescheduleBiweekly], which never ask.
  /// Returns false when notifications are refused, so the caller can say
  /// so: nothing can be shown until they are allowed in the phone settings.
  static Future<bool> scheduleReminder(B12ReminderSettings requested) async {
    await cancelReminder();

    if (!requested.enabled) {
      await saveSettings(requested);
      return true;
    }

    final settings = await _withBiweeklyAnchor(requested);

    // "enabled" must persist even without OS notification permission —
    // permission only gates whether we can actually schedule it. Once
    // allowed in the phone settings, the next launch schedules it.
    final granted = await _notificationService.requestPermissions();
    if (granted) {
      await _scheduleNotifications(settings);
    }

    // Save the settings regardless of whether scheduling succeeded.
    await saveSettings(settings);
    return granted;
  }

  /// Schedules the OS notifications of [settings] (biweekly: with its start
  /// date, see [_withBiweeklyAnchor]).
  static Future<void> _scheduleNotifications(
      B12ReminderSettings settings) async {
    switch (settings.frequency) {
      case ReminderFrequency.daily:
        await _notificationService.scheduleDailyNotification(
          id: _notificationId,
          title: _title,
          body: _body,
          hour: settings.hour,
          minute: settings.minute,
          payload: 'b12_reminder',
        );
        break;

      case ReminderFrequency.weekly:
        if (settings.dayOfWeek != null) {
          await _notificationService.scheduleWeeklyNotification(
            id: _notificationId,
            title: _title,
            body: _body,
            dayOfWeek: settings.dayOfWeek!,
            hour: settings.hour,
            minute: settings.minute,
            payload: 'b12_reminder',
          );
        }
        break;

      case ReminderFrequency.twiceWeekly:
        if (settings.daysOfWeek != null && settings.daysOfWeek!.length == 2) {
          final sorted = List<int>.from(settings.daysOfWeek!)..sort();
          await _notificationService.scheduleWeeklyNotification(
            id: _notificationId,
            title: _title,
            body: _body,
            dayOfWeek: sorted[0],
            hour: settings.hour,
            minute: settings.minute,
            payload: 'b12_reminder',
          );
          await _notificationService.scheduleWeeklyNotification(
            id: _secondDayNotificationId,
            title: _title,
            body: _body,
            dayOfWeek: sorted[1],
            hour: settings.hour,
            minute: settings.minute,
            payload: 'b12_reminder',
          );
        }
        break;

      case ReminderFrequency.biweekly:
        if (settings.dayOfWeek != null) {
          await _scheduleBiweekly(settings);
        }
        break;

      case ReminderFrequency.monthly:
        await _notificationService.scheduleMonthlyNotification(
          id: _notificationId,
          title: _title,
          body: _body,
          dayOfMonth: settings.dayOfMonth ?? 1,
          hour: settings.hour,
          minute: settings.minute,
          payload: 'b12_reminder',
        );
        break;
    }
  }

  /// Plans the next [_biweeklyPlanned] biweekly reminders as one-shot
  /// notifications ([settings] must have its anchor, see
  /// [_withBiweeklyAnchor]).
  static Future<void> _scheduleBiweekly(B12ReminderSettings settings) async {
    final now = DateTime.now();
    final dates = biweeklyDates(
      settings,
      now: now,
      takenToday: await _isTakenOnDay(now),
    );
    for (var i = 0; i < dates.length; i++) {
      final date = dates[i];
      await _notificationService.scheduleNotification(
        id: _firstBiweeklyId + i,
        title: _title,
        body: _body,
        scheduledDate: tz.TZDateTime(
            tz.local, date.year, date.month, date.day, date.hour, date.minute),
        payload: 'b12_reminder_biweekly',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_nextBiweeklyKey, dates.first.millisecondsSinceEpoch);
  }

  /// Schedules the saved reminders again, without asking for any permission
  /// (on Android 14+, asking opens the "Alarmes et rappels" settings page).
  /// Called at each launch: brings back reminders the OS dropped (app
  /// force-stopped, battery savers), follows a timezone change, repairs
  /// those stuck an hour off by a clock change, and keeps the biweekly ones
  /// planned ahead. Biweekly reminders set up without a start date (they
  /// went off every week) get one.
  static Future<void> reschedule() => _rescheduleSilently(biweeklyOnly: false);

  /// [reschedule] for biweekly reminders only, whose one-shots change when
  /// today's intake is recorded or removed, or once the first has passed.
  static Future<void> rescheduleBiweekly() =>
      _rescheduleSilently(biweeklyOnly: true);

  static Future<void> _rescheduleSilently({required bool biweeklyOnly}) async {
    try {
      final stored = await getSettings();
      if (!stored.enabled) return;
      if (biweeklyOnly && stored.frequency != ReminderFrequency.biweekly) {
        return;
      }
      // Nothing can be planned before the launch sets the timezone (a resume
      // or an intake from the notification in the first seconds): leave the
      // reminders as they are, the launch plans them again right after.
      if (!NotificationService.timezoneReady) return;

      final settings = await _withBiweeklyAnchor(stored);
      if (settings.biweeklyStartDate != stored.biweeklyStartDate) {
        await saveSettings(settings);
      }

      await cancelReminder();
      if (!await _notificationService.areNotificationsEnabled()) return;
      await _scheduleNotifications(settings);
    } catch (e) {
      debugPrint('B12ReminderService: reschedule failed: $e');
    }
  }

  /// Call on app resume: plans the biweekly reminders again once the first
  /// planned one has passed.
  static Future<void> checkAndRescheduleIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final nextMillis = prefs.getInt(_nextBiweeklyKey);
    if (nextMillis == null ||
        DateTime.fromMillisecondsSinceEpoch(nextMillis)
            .isBefore(DateTime.now())) {
      await rescheduleBiweekly();
    }
  }

  /// Cancels every B12 reminder: [_notificationId] is also the single
  /// biweekly one-shot of earlier versions.
  static Future<void> cancelReminder() async {
    await _notificationService.cancelNotification(_notificationId);
    await _notificationService.cancelNotification(_secondDayNotificationId);
    for (var i = 0; i < _biweeklyPlanned; i++) {
      await _notificationService.cancelNotification(_firstBiweeklyId + i);
    }
  }

  /// Biweekly [settings] with a start date on the configured weekday: kept
  /// when it has one, computed from the intake history otherwise (none
  /// yet, or the weekday changed). Other frequencies: [settings] as is.
  static Future<B12ReminderSettings> _withBiweeklyAnchor(
      B12ReminderSettings settings) async {
    if (settings.frequency != ReminderFrequency.biweekly ||
        settings.dayOfWeek == null) {
      return settings;
    }
    final start = settings.biweeklyStartDate;
    if (start != null && start.weekday == settings.dayOfWeek) return settings;

    final intakes = await getB12Intakes();
    final anchor = biweeklyAnchor(
      dayOfWeek: settings.dayOfWeek!,
      hour: settings.hour,
      minute: settings.minute,
      lastIntake: intakes.isEmpty ? null : intakes.first.date,
      now: DateTime.now(),
    );
    // Stored as an instant: at noon, it stays on the same calendar day
    // after a timezone change of up to 12 hours.
    return settings.copyWith(
      biweeklyStartDate: DateTime(anchor.year, anchor.month, anchor.day, 12),
    );
  }

  /// First reminder of the biweekly cycle (a day on [dayOfWeek]); then
  /// every other week. Two weeks after the [dayOfWeek] the last intake
  /// counts for (the nearest one: a dose taken a day early or late still
  /// counts for that week's reminder), unless that has passed already.
  /// Otherwise the next reminder slot.
  @visibleForTesting
  static DateTime biweeklyAnchor({
    required int dayOfWeek,
    required int hour,
    required int minute,
    DateTime? lastIntake,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    if (lastIntake != null) {
      var offset = (dayOfWeek - lastIntake.weekday) % 7;
      if (offset > 3) offset -= 7;
      final afterIntake = DateTime(lastIntake.year, lastIntake.month,
          lastIntake.day + offset + 14, hour, minute);
      if (afterIntake.isAfter(now)) {
        return DateTime(afterIntake.year, afterIntake.month, afterIntake.day);
      }
    }

    var offset = (dayOfWeek - today.weekday) % 7;
    final slotToday =
        DateTime(today.year, today.month, today.day, hour, minute);
    if (offset == 0 && !slotToday.isAfter(now)) offset = 7;
    return DateTime(today.year, today.month, today.day + offset);
  }

  /// The next [count] biweekly reminders after [now]: the configured
  /// weekday and time, every other week from the start date (required),
  /// none before it. Today's is skipped once [takenToday]. Built from
  /// calendar fields, not by adding durations, so the time stays put across
  /// a DST change.
  @visibleForTesting
  static List<DateTime> biweeklyDates(
    B12ReminderSettings settings, {
    required DateTime now,
    bool takenToday = false,
    int count = _biweeklyPlanned,
  }) {
    final start = settings.biweeklyStartDate!;
    final anchor = DateTime(start.year, start.month, start.day);
    final today = DateTime(now.year, now.month, now.day);
    final from = anchor.isAfter(today) ? anchor : today;
    var day = DateTime(from.year, from.month,
        from.day + (settings.dayOfWeek! - from.weekday) % 7);
    if (!_isBiweeklyWeek(anchor, day)) {
      day = DateTime(day.year, day.month, day.day + 7);
    }

    final dates = <DateTime>[];
    while (dates.length < count) {
      final date = DateTime(
          day.year, day.month, day.day, settings.hour, settings.minute);
      if (date.isAfter(now) && !(takenToday && _isSameDay(date, now))) {
        dates.add(date);
      }
      day = DateTime(day.year, day.month, day.day + 14);
    }
    return dates;
  }

  /// Whether [day] is in a reminder week of the cycle started at [anchor].
  /// Counted in calendar days ([calendarDaysBetween]): a local
  /// `difference()` loses an hour at the March change, which used to put
  /// the summer reminders a week late.
  static bool _isBiweeklyWeek(DateTime anchor, DateTime day) =>
      (calendarDaysBetween(anchor, day) / 7).floor().isEven;

  /// Cancels the scheduled reminder and turns it off, keeping the
  /// frequency/time so it can be re-enabled in one tap. Called on logout /
  /// account deletion: the reminder is a personal, account-scoped routine
  /// and must not keep firing for the next account on this device.
  static Future<void> disable() async {
    final settings = await getSettings();
    if (!settings.enabled) return;
    await scheduleReminder(settings.copyWith(enabled: false));
  }

  /// Get next scheduled notification time. If today's dose was already
  /// taken, today's slot (even if its time-of-day hasn't passed yet) is
  /// skipped in favor of the next one — otherwise a same-day reminder would
  /// keep reading as "due today" right after the user just took it.
  static Future<DateTime?> getNextNotificationTime() async {
    final settings = await getSettings();

    if (!settings.enabled) {
      return null;
    }

    final now = DateTime.now();
    final skipToday = await _isTakenOnDay(now);

    switch (settings.frequency) {
      case ReminderFrequency.daily:
        var nextTime = DateTime(
          now.year,
          now.month,
          now.day,
          settings.hour,
          settings.minute,
        );

        // Calendar fields, not add(): the hour stays put across a clock
        // change (same below)
        if (nextTime.isBefore(now) || skipToday) {
          nextTime = DateTime(
              now.year, now.month, now.day + 1, settings.hour, settings.minute);
        }

        return nextTime;

      case ReminderFrequency.weekly:
        if (settings.dayOfWeek == null) return null;

        int daysUntilTarget = (settings.dayOfWeek! - now.weekday) % 7;
        if (daysUntilTarget == 0) {
          final todayScheduledTime = DateTime(
            now.year,
            now.month,
            now.day,
            settings.hour,
            settings.minute,
          );
          if (todayScheduledTime.isBefore(now) || skipToday) {
            daysUntilTarget = 7;
          }
        }

        return DateTime(
          now.year,
          now.month,
          now.day + daysUntilTarget,
          settings.hour,
          settings.minute,
        );

      case ReminderFrequency.twiceWeekly:
        if (settings.daysOfWeek == null || settings.daysOfWeek!.length != 2) {
          return null;
        }

        DateTime? earliest;
        for (final day in settings.daysOfWeek!) {
          int daysUntil = (day - now.weekday) % 7;
          if (daysUntil == 0) {
            final todayTime = DateTime(
              now.year,
              now.month,
              now.day,
              settings.hour,
              settings.minute,
            );
            if (todayTime.isBefore(now) || skipToday) {
              daysUntil = 7;
            }
          }

          final candidate = DateTime(
            now.year,
            now.month,
            now.day + daysUntil,
            settings.hour,
            settings.minute,
          );

          if (earliest == null || candidate.isBefore(earliest)) {
            earliest = candidate;
          }
        }

        return earliest;

      case ReminderFrequency.biweekly:
        if (settings.dayOfWeek == null) return null;
        return biweeklyDates(
          await _withBiweeklyAnchor(settings),
          now: now,
          takenToday: skipToday,
          count: 1,
        ).first;

      case ReminderFrequency.monthly:
        final dayOfMonth = settings.dayOfMonth ?? 1;
        var candidate = DateTime(
          now.year,
          now.month,
          dayOfMonth,
          settings.hour,
          settings.minute,
        );
        if (candidate.isBefore(now) ||
            (skipToday && _isSameDay(candidate, now))) {
          candidate = DateTime(
            now.year,
            now.month + 1,
            dayOfMonth,
            settings.hour,
            settings.minute,
          );
        }
        return candidate;
    }
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Whether an intake was recorded for [day]'s calendar date.
  static Future<bool> _isTakenOnDay(DateTime day) async {
    final prefs = await SharedPreferences.getInstance();
    final intakes = await _loadIntakes(prefs);
    final key = _dayFormat.format(DateTime(day.year, day.month, day.day));
    return intakes.any((intake) => _dayFormat.format(intake.date) == key);
  }

  /// Intakes are stored as JSON entries `{"date": "yyyy-MM-dd",
  /// "frequency": "biweekly"}`. The date is a calendar day (not an epoch
  /// timestamp) so it can't shift, get re-uploaded, or get duplicated by
  /// sync when the device changes timezone.
  static final DateFormat _dayFormat = DateFormat('yyyy-MM-dd');

  /// Loads the intake history, migrating legacy entries in place: epoch-millis
  /// (pre-sync format) and bare `yyyy-MM-dd` strings (pre-frequency format).
  /// Legacy entries get a null frequency until sync backfills it.
  static Future<List<B12Intake>> _loadIntakes(SharedPreferences prefs) async {
    final raw = prefs.getStringList(_intakeHistoryKey) ?? [];
    var migrated = false;
    final byDay = <String, B12Intake>{};
    for (final entry in raw) {
      String? day;
      String? frequency;
      if (entry.startsWith('{')) {
        try {
          final decoded = json.decode(entry) as Map<String, dynamic>;
          day = decoded['date'] as String?;
          frequency = decoded['frequency'] as String?;
        } catch (e) {
          migrated = true; // drop the unreadable entry
          continue;
        }
      } else if (entry.contains('-')) {
        migrated = true;
        day = entry;
      } else {
        migrated = true;
        final millis = int.tryParse(entry);
        if (millis == null) continue;
        day = _dayFormat.format(DateTime.fromMillisecondsSinceEpoch(millis));
      }
      final date = day == null ? null : DateTime.tryParse(day);
      if (date == null) continue;
      _putIntake(byDay, B12Intake(date: date, frequency: frequency));
    }
    final intakes = byDay.values.toList();
    if (migrated) await _saveIntakes(prefs, intakes);
    return intakes;
  }

  /// Index an intake by its day, preferring an entry that knows its
  /// frequency when the same day appears twice.
  static void _putIntake(Map<String, B12Intake> byDay, B12Intake intake) {
    final key = _dayFormat.format(intake.date);
    final existing = byDay[key];
    if (existing == null ||
        (existing.frequency == null && intake.frequency != null)) {
      byDay[key] = intake;
    }
  }

  static Future<void> _saveIntakes(
      SharedPreferences prefs, List<B12Intake> intakes) async {
    await prefs.setStringList(
      _intakeHistoryKey,
      intakes
          .map((intake) => json.encode({
                'date': _dayFormat.format(intake.date),
                'frequency': intake.frequency,
              }))
          .toList(),
    );
  }

  /// Record a B12 intake for [day] (today by default — a past day when
  /// correcting the history calendar), snapshotting the frequency currently
  /// in effect: the streak judges each intake against the rhythm it was
  /// taken under, and the server needs it to score intakes fairly.
  static Future<void> recordB12Intake({DateTime? day}) async {
    final prefs = await SharedPreferences.getInstance();
    final intakes = await _loadIntakes(prefs);

    final target = day ?? DateTime.now();
    final targetDate = DateTime(target.year, target.month, target.day);
    final targetKey = _dayFormat.format(targetDate);

    if (intakes.any((intake) => _dayFormat.format(intake.date) == targetKey)) {
      return;
    }

    final settings = await getSettings();
    intakes.add(B12Intake(
      date: targetDate,
      frequency: reminderFrequencyToApi(settings.frequency),
    ));
    await _saveIntakes(prefs, intakes);
    _notifyHistoryChanged();

    // Biweekly's notifications are one-offs (unlike the other frequencies'
    // OS-repeating triggers): drop today's once taken.
    if (_isSameDay(targetDate, DateTime.now())) {
      await rescheduleBiweekly();
    }

    // Mirror the intake to the API (offline-safe, queued)
    unawaited(B12SyncService.onIntakeRecorded(targetDate, settings.frequency));
  }

  /// Days ('yyyy-MM-dd') on which "J'ai pris ma B12" was pressed on a
  /// reminder, not recorded by the app yet ([applyNotificationIntakes]). In
  /// [SharedPreferencesAsync], which has no cache: the button runs in an
  /// isolate of its own while the app's may be running too, and each
  /// [SharedPreferences] cache would miss the other's writes.
  static const String _fromNotificationKey = 'b12_intakes_from_notification';

  /// The reminder's "J'ai pris ma B12" button, in the isolate the
  /// notification plugin starts for it (no app init: no session, no
  /// timezone). Only notes the day: the history is written by the app alone,
  /// in [applyNotificationIntakes], so no isolate overwrites the other's.
  static Future<void> recordIntakeFromNotification() async {
    final store = SharedPreferencesAsync();
    final now = DateTime.now();
    final today = _dayFormat.format(DateTime(now.year, now.month, now.day));
    final pending = await store.getStringList(_fromNotificationKey) ?? [];
    if (pending.contains(today)) return;
    await store.setStringList(_fromNotificationKey, [...pending, today]);
  }

  static Future<void> _applying = Future.value();

  /// Records the days noted by [recordIntakeFromNotification], like the
  /// app's own button ([recordB12Intake]: screens, API, biweekly reminder).
  /// At launch, on resume, and right away when the app is running (port of
  /// [NotificationService]). Calls are chained, not run side by side.
  static Future<void> applyNotificationIntakes() =>
      _applying = _applying.then((_) => _applyNotificationIntakes());

  static Future<void> _applyNotificationIntakes() async {
    try {
      final store = SharedPreferencesAsync();
      final days = await store.getStringList(_fromNotificationKey) ?? [];
      if (days.isEmpty) return;
      for (final day in days) {
        final date = DateTime.tryParse(day);
        if (date == null) continue;
        await recordB12Intake(day: date);
        AnalyticsService.event('B12', 'Prise notée', name: 'Notification');
      }
      // Only those recorded: one pressed meanwhile waits for the next pass
      final left = (await store.getStringList(_fromNotificationKey) ?? [])
          .where((day) => !days.contains(day))
          .toList();
      if (left.isEmpty) {
        await store.remove(_fromNotificationKey);
      } else {
        await store.setStringList(_fromNotificationKey, left);
      }
    } catch (e) {
      debugPrint('B12ReminderService: notification intakes failed: $e');
    }
  }

  /// Remove the intake recorded for [day], e.g. a day marked by mistake
  /// from the history calendar. No-op when nothing was recorded that day.
  static Future<void> removeB12Intake(DateTime day) async {
    final prefs = await SharedPreferences.getInstance();
    final intakes = await _loadIntakes(prefs);

    final targetDate = DateTime(day.year, day.month, day.day);
    final targetKey = _dayFormat.format(targetDate);
    final remaining = intakes
        .where((intake) => _dayFormat.format(intake.date) != targetKey)
        .toList();
    if (remaining.length == intakes.length) return;

    await _saveIntakes(prefs, remaining);
    _notifyHistoryChanged();

    // Un-taking today makes today's biweekly slot due again.
    if (_isSameDay(targetDate, DateTime.now())) {
      await rescheduleBiweekly();
    }

    unawaited(B12SyncService.onIntakeRemoved(targetDate));
  }

  /// Replace the whole local history. Used when the device's history was
  /// recorded under another account and must be swapped for the current
  /// account's server-side history.
  static Future<void> replaceIntakeHistory(List<B12Intake> intakes) async {
    final prefs = await SharedPreferences.getInstance();
    final byDay = <String, B12Intake>{};
    for (final intake in intakes) {
      _putIntake(byDay, intake);
    }
    await _saveIntakes(prefs, byDay.values.toList());
    _notifyHistoryChanged();
  }

  /// Merge intakes into the local history (union, never removes days).
  /// Used to restore the server-side history on a new device or after a
  /// reinstall; also backfills the frequency of local days that predate
  /// frequency tracking. Returns the number of days actually added.
  static Future<int> mergeIntakeHistory(List<B12Intake> incoming) async {
    final prefs = await SharedPreferences.getInstance();
    final intakes = await _loadIntakes(prefs);
    final byDay = <String, B12Intake>{
      for (final intake in intakes) _dayFormat.format(intake.date): intake,
    };

    var added = 0;
    var backfilled = false;
    for (final intake in incoming) {
      final key = _dayFormat.format(intake.date);
      final existing = byDay[key];
      if (existing == null) {
        byDay[key] = intake;
        added++;
      } else if (existing.frequency == null && intake.frequency != null) {
        byDay[key] = intake;
        backfilled = true;
      }
    }
    if (added > 0 || backfilled) {
      await _saveIntakes(prefs, byDay.values.toList());
      _notifyHistoryChanged();
    }
    return added;
  }

  /// Get the B12 intakes, sorted descending (most recent first).
  /// Dates are local-midnight [DateTime]s.
  static Future<List<B12Intake>> getB12Intakes() async {
    final prefs = await SharedPreferences.getInstance();
    final intakes = await _loadIntakes(prefs);
    intakes.sort((a, b) => b.date.compareTo(a.date));
    return intakes;
  }

  /// Get the B12 intake days, sorted descending (most recent first).
  static Future<List<DateTime>> getB12IntakeHistory() async {
    final intakes = await getB12Intakes();
    return intakes.map((intake) => intake.date).toList();
  }

  /// Current streak: days covered by the unbroken chain of on-schedule
  /// intakes through today. Counting days (not intakes) keeps it fair across
  /// rhythms — a week on schedule is worth 7 whether daily or weekly.
  ///
  /// Each intake allows a gap based on the frequency in effect when it was
  /// recorded, so a history mixing rhythms is scored the way it was lived.
  /// Intakes with no snapshot fall back to the configured frequency.
  static Future<int> getB12Streak() async {
    final intakes = await getB12Intakes();
    if (intakes.isEmpty) return 0;

    final settings = await getSettings();
    int maxGapAfter(B12Intake intake) => _maxGapDaysForFrequency(
        reminderFrequencyFromApi(intake.frequency) ?? settings.frequency);

    final today = DateTime.now();

    // Streak is broken if the latest intake is already overdue
    if (calendarDaysBetween(intakes.first.date, today) >
        maxGapAfter(intakes.first)) {
      return 0;
    }

    DateTime chainStart = intakes.first.date;
    for (int i = 0; i < intakes.length - 1; i++) {
      final older = intakes[i + 1];
      if (calendarDaysBetween(older.date, intakes[i].date) <=
          maxGapAfter(older)) {
        chainStart = older.date;
      } else {
        break;
      }
    }
    final days = calendarDaysBetween(chainStart, today) + 1;
    // A clock/timezone change can leave the latest intake in the future;
    // a non-empty, non-overdue history is a streak of at least 1.
    return days < 1 ? 1 : days;
  }

  /// Signed count of calendar days from [from] to [to]. Local
  /// `difference().inDays` is one hour short across a DST spring-forward;
  /// diffing as UTC keeps every day exactly 24h.
  static int calendarDaysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  /// "aujourd'hui" / "demain" / the weekday otherwise, in the app's language — the relative-day
  /// phrasing shared by every screen that shows a B12 reminder date
  /// (Paramètres, l'historique, la configuration).
  static String relativeDayLabel(DateTime date) {
    final inDays = calendarDaysBetween(DateTime.now(), date);
    if (inDays <= 0) return l10n.dayToday;
    if (inDays == 1) return l10n.dayTomorrow;
    return DateFormat('EEEE d MMMM', LanguageService.formatLocale).format(date);
  }

  /// Maximum days between two intakes before the streak breaks
  /// (expected interval plus a small grace period)
  static int _maxGapDaysForFrequency(ReminderFrequency frequency) {
    switch (frequency) {
      case ReminderFrequency.daily:
        return 1;
      case ReminderFrequency.twiceWeekly:
        return 5;
      case ReminderFrequency.weekly:
        return 8;
      case ReminderFrequency.biweekly:
        return 16;
      case ReminderFrequency.monthly:
        return 33; // longest month (31) + 2
    }
  }

  /// Check if notifications are enabled in system settings
  static Future<bool> areNotificationsEnabled() async {
    return await _notificationService.areNotificationsEnabled();
  }

  /// Whether [day] was an expected intake day under [settings] — lets the
  /// history calendar tell a genuinely missed day from one the rhythm never
  /// required. Always false when reminders were never enabled.
  ///
  /// Frequency isn't tracked historically (only per-intake — see
  /// [B12Intake.frequency]), so this projects the *current* settings back
  /// across the calendar, same as the streak calculation's fallback.
  static bool isDueDay(DateTime day, B12ReminderSettings settings) {
    if (!settings.enabled) return false;
    switch (settings.frequency) {
      case ReminderFrequency.daily:
        return true;
      case ReminderFrequency.weekly:
        return settings.dayOfWeek != null && day.weekday == settings.dayOfWeek;
      case ReminderFrequency.twiceWeekly:
        return settings.daysOfWeek?.contains(day.weekday) ?? false;
      case ReminderFrequency.biweekly:
        if (settings.dayOfWeek == null || day.weekday != settings.dayOfWeek) {
          return false;
        }
        final start = settings.biweeklyStartDate;
        if (start == null) return true;
        // Nothing due before the cycle's first reminder
        if (calendarDaysBetween(start, day) < 0) return false;
        return _isBiweeklyWeek(start, day);
      case ReminderFrequency.monthly:
        return day.day == (settings.dayOfMonth ?? 1);
    }
  }
}
