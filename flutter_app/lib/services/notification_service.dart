import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vegan_app/l10n/l10n.dart';
import '../themes/app_colors.dart';
import 'b12_reminder_service.dart';
import 'push_notification_service.dart';

/// A notification action pressed without opening the app ("J'ai pris ma
/// B12" of the B12 reminders). The plugin runs it in an isolate of its own,
/// app open, in the background or closed: none of the app's init has run
/// there, and the app's isolate (if any) keeps its own preferences cache.
@pragma('vm:entry-point')
Future<void> onNotificationActionInBackground(
    NotificationResponse response) async {
  if (response.actionId != NotificationService.b12TakenActionId) return;
  DartPluginRegistrant.ensureInitialized();
  await B12ReminderService.recordIntakeFromNotification();
  // The app is running: it records the intake right away. Otherwise (or if
  // the port outlived its isolate) at its next launch or resume.
  IsolateNameServer.lookupPortByName(NotificationService._b12TakenPortName)
      ?.send(null);
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// The "Alarmes et rappels" page was opened once (Android 12+)
  static const String _exactAlarmsAskedKey = 'exact_alarms_permission_asked';

  /// "J'ai pris ma B12" button of the B12 reminders, handled by
  /// [onNotificationActionInBackground]. On iOS, it comes from the
  /// reminders' category, registered at init.
  static const String b12TakenActionId = 'b12_taken';
  static const String _b12CategoryId = 'b12_reminder';

  /// Port through which [onNotificationActionInBackground] tells the app's
  /// isolate, when it runs, that an intake waits to be recorded.
  static const String _b12TakenPortName = 'b12_taken_from_notification';

  bool _isInitialized = false;
  bool _isCoreInitialized = false;

  /// Whether [initialize] set the local timezone (`tz.local` throws before):
  /// nothing can be scheduled until then.
  static bool get timezoneReady => _timezoneReady;
  static bool _timezoneReady = false;

  static final Completer<void> _launchCheckCompleter = Completer<void>();

  /// Resolves once the cold-start "was the app launched by tapping a
  /// notification?" check has run (via [checkLaunchedFromNotification] or
  /// [initialize], whichever runs first) — i.e. once [navigateToProfile] /
  /// [showAnniversary] are known to reflect the launch notification, if
  /// any. Callers that need to know before rendering (e.g. deciding the
  /// initial tab) should await this with their own bounded timeout, since
  /// it depends on a native platform-channel round trip.
  static Future<void> get launchDetailsReady => _launchCheckCompleter.future;

  /// Notifier that fires when a B12 notification is tapped.
  /// Listeners (e.g. home page) should navigate to the profile tab.
  static final ValueNotifier<bool> navigateToProfile =
      ValueNotifier<bool>(false);

  /// Notifier that fires when a vegan anniversary notification is tapped.
  /// Listeners (e.g. home page) should show the congratulation popup.
  static final ValueNotifier<bool> showAnniversary =
      ValueNotifier<bool>(false);

  /// Notifier for jumping to the Scan tab from a page that may be pushed
  /// several routes deep (e.g. the scan/sent-products history empty
  /// states, reached via Settings). Listeners (the home page) should pop
  /// back to the root route and select the Scan tab.
  static final ValueNotifier<bool> navigateToScan = ValueNotifier<bool>(false);

  /// Notifier that fires when a Veganuary daily reminder is tapped.
  /// Listeners (the home page) should select the Veganuary tab.
  static final ValueNotifier<bool> navigateToVeganuary =
      ValueNotifier<bool>(false);

  /// Minimal, fast-as-possible init: just enough of the plugin to read
  /// whether this cold start came from tapping a notification
  /// ([navigateToProfile] / [showAnniversary] are set accordingly).
  /// Safe to call before [initialize] (and to call [initialize]
  /// afterwards — the plugin is only initialized once).
  Future<void> checkLaunchedFromNotification() => _ensureCoreInitialized();

  Future<void> _ensureCoreInitialized() async {
    if (_isCoreInitialized) return;
    try {
      // Use default icon (app icon) for Android
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      final initSettings = InitializationSettings(
        android: androidSettings,
        iOS: _iosSettings,
      );

      _listenToB12TakenFromNotification();
      await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
        onDidReceiveBackgroundNotificationResponse:
            onNotificationActionInBackground,
      );

      _isCoreInitialized = true;

      // Handle cold start: app was launched by tapping a notification
      await _handleAppLaunchFromNotification();
    } finally {
      if (!_launchCheckCompleter.isCompleted) {
        _launchCheckCompleter.complete();
      }
    }
  }

  DarwinInitializationSettings get _iosSettings => DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: [
          DarwinNotificationCategory(
            _b12CategoryId,
            // No foreground option: handled without opening the app
            actions: [
              DarwinNotificationAction.plain(b12TakenActionId, l10n.b12Taken),
            ],
          ),
        ],
      );

  /// The texts the system keeps, in the app's new language: the button of
  /// the B12 reminders (iOS) and the kinds of notification (Android). The
  /// scheduled reminders keep theirs until planned again.
  Future<void> onLanguageChanged() async {
    if (!_isInitialized) return;
    await _notifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.initialize(
          _iosSettings,
          onDidReceiveNotificationResponse: _onNotificationTap,
          onDidReceiveBackgroundNotificationResponse:
              onNotificationActionInBackground,
        );
    await _createNotificationChannel();
  }

  /// Takes in, while the app runs, the intakes recorded by
  /// [onNotificationActionInBackground]. A port left by a previous isolate
  /// (hot restart) is replaced.
  void _listenToB12TakenFromNotification() {
    final port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_b12TakenPortName);
    IsolateNameServer.registerPortWithName(port.sendPort, _b12TakenPortName);
    port.listen((_) => B12ReminderService.applyNotificationIntakes());
  }

  /// Initialize the notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await _ensureCoreInitialized();

      // Initialize timezone database
      tz.initializeTimeZones();

      // Get the device's local timezone
      final TimezoneInfo timeZoneInfos =
          await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneInfos.identifier));
      _timezoneReady = true;

      // Explicitly create notification channel for Android
      await _createNotificationChannel();

      _isInitialized = true;

      if (kDebugMode) {
        print('Notification service initialized successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error initializing notification service: $e');
      }
      // Try to recover by canceling all notifications
      try {
        await _notifications.cancelAll();
        if (kDebugMode) {
          print('Cleared all notifications after initialization error');
        }
      } catch (clearError) {
        if (kDebugMode) {
          print('Failed to clear notifications: $clearError');
        }
      }
      _isInitialized = true; // Mark as initialized even with errors
    }
  }

  /// Create notification channel for Android
  Future<void> _createNotificationChannel() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin != null) {
        final androidChannel = AndroidNotificationChannel(
          'b12_reminders',
          l10n.channelB12,
          description:
              l10n.channelB12Detail,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(androidChannel);

        final anniversaryChannel = AndroidNotificationChannel(
          'vegan_anniversary',
          l10n.channelAnniversary,
          description:
              l10n.channelAnniversaryDetail,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(anniversaryChannel);

        final veganuaryChannel = AndroidNotificationChannel(
          'veganuary_reminders',
          l10n.channelCourse,
          description: l10n.channelCourseDetail,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(veganuaryChannel);

        // Server pushes (FCM), set as the default channel in the manifest
        final pushChannel = AndroidNotificationChannel(
          'push_notifications',
          l10n.channelPush,
          description: l10n.channelPushDetail,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );

        await androidPlugin.createNotificationChannel(pushChannel);

        if (kDebugMode) {
          print('Notification channel created for Android');

          // Verify the channel was created
          final channels = await androidPlugin.getNotificationChannels();
          print('Available channels: ${channels?.map((c) => c.id).toList()}');
        }
      }
    }
  }

  /// Check if the app was launched by tapping a notification (cold start)
  Future<void> _handleAppLaunchFromNotification() async {
    final launchDetails =
        await _notifications.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse != null) {
      final payload = launchDetails.notificationResponse!.payload ?? '';
      if (payload.startsWith('b12_reminder')) {
        navigateToProfile.value = true;
      } else if (payload.startsWith('vegan_anniversary')) {
        showAnniversary.value = true;
      } else if (payload.startsWith('veganuary_reminder')) {
        navigateToVeganuary.value = true;
      } else if (OpenedPush.fromPayload(payload) case final push?) {
        PushNotificationService.opened.value = push;
      }
    }
  }

  /// Handle notification tap or action button press
  void _onNotificationTap(NotificationResponse response) {
    if (kDebugMode) {
      print(
          'Notification tapped: ${response.payload}, actionId: ${response.actionId}');
    }

    final payload = response.payload ?? '';
    if (payload.startsWith('b12_reminder')) {
      // Signal listeners to navigate to the profile page
      navigateToProfile.value = true;
    } else if (payload.startsWith('vegan_anniversary')) {
      // Signal listeners to show the anniversary congratulation popup
      showAnniversary.value = true;
    } else if (payload.startsWith('veganuary_reminder')) {
      navigateToVeganuary.value = true;
    } else if (OpenedPush.fromPayload(payload) case final push?) {
      // Server push shown while the app was open (see showPush)
      PushNotificationService.opened.value = push;
    }
  }

  /// Pick the Android schedule mode based on the exact-alarm permission.
  ///
  /// `SCHEDULE_EXACT_ALARM` is denied by default on Android 13+ (a distinct
  /// permission from POST_NOTIFICATIONS). Scheduling with
  /// [AndroidScheduleMode.exactAllowWhileIdle] without it throws a
  /// `PlatformException("exact_alarms_not_permitted")`. We fall back to the
  /// inexact mode so scheduling never throws 
  Future<AndroidScheduleMode> _androidScheduleMode() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final canExact =
          await androidPlugin?.canScheduleExactNotifications() ?? false;
      return canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    }
    return AndroidScheduleMode.exactAllowWhileIdle;
  }

  /// Request notification permissions
  Future<bool> requestPermissions() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android 13+ requires runtime permission
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin != null) {
        // Request notification permission
        final granted =
            await androidPlugin.requestNotificationsPermission() ?? false;
        if (kDebugMode) {
          print('Notification permission granted: $granted');
        }

        if (granted) await _requestExactAlarmsOnce(androidPlugin);

        return granted;
      }
      return true; // Older Android versions
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final iosPlugin = _notifications.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

      if (iosPlugin != null) {
        final granted = await iosPlugin.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    }
    return true;
  }

  /// Android 12+: exact alarms (off by default from Android 14) are asked
  /// on their own settings page, "Alarmes et rappels". Opened once, not at
  /// each reminder saved: without them, reminders still come, up to about
  /// an hour late ([_androidScheduleMode]).
  Future<void> _requestExactAlarmsOnce(
      AndroidFlutterLocalNotificationsPlugin androidPlugin) async {
    final canScheduleExact =
        await androidPlugin.canScheduleExactNotifications();
    if (kDebugMode) {
      print('Can schedule exact alarms: $canScheduleExact');
    }
    if (canScheduleExact != false) return;

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_exactAlarmsAskedKey) ?? false) return;
    await prefs.setBool(_exactAlarmsAskedKey, true);

    final exactAlarmGranted =
        await androidPlugin.requestExactAlarmsPermission();
    if (kDebugMode) {
      print('Exact alarm permission granted: $exactAlarmGranted');
    }
  }

  /// Details of the B12 notifications: the reminders have the "J'ai pris
  /// ma B12" button ([b12TakenActionId]), the test notification doesn't.
  NotificationDetails _getNotificationDetails({bool takenAction = true}) {
    final androidDetails = AndroidNotificationDetails(
      'b12_reminders',
      l10n.channelB12,
      channelDescription:
          l10n.channelB12Detail,
      importance: Importance.high,
      priority: Priority.high,
      // Small white icon for status bar
      icon: 'ic_notification',
      color: kLogoGreen,
      // Large colored icon showing the app's logo
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      playSound: true,
      enableVibration: true,
      channelShowBadge: true,
      visibility: NotificationVisibility.public,
      ongoing: false,
      autoCancel: true,
      // Without opening the app (showsUserInterface false), and the
      // notification goes away
      actions: takenAction
          ? [
              AndroidNotificationAction(b12TakenActionId, l10n.b12Taken),
            ]
          : null,
    );

    final iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: takenAction ? _b12CategoryId : null,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  /// Notification details for vegan anniversary notifications
  NotificationDetails _getAnniversaryNotificationDetails() {
    final androidDetails = AndroidNotificationDetails(
      'vegan_anniversary',
      l10n.channelAnniversary,
      channelDescription:
          l10n.channelAnniversaryDetail,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_notification',
      color: kLogoGreen,
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      playSound: true,
      enableVibration: true,
      channelShowBadge: true,
      visibility: NotificationVisibility.public,
      ongoing: false,
      autoCancel: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  /// Schedule a yearly notification that repeats on the same date every year.
  Future<void> scheduleAnnualNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    String? payload,
  }) async {
    final details = _getAnniversaryNotificationDetails();

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dateAndTime,
      payload: payload,
    );

    if (kDebugMode) {
      print('Scheduled annual notification for: $scheduledDate');
    }
  }

  /// Schedule a one-shot Veganuary reminder (its own channel, and a tap
  /// opens the Veganuary tab).
  Future<void> scheduleVeganuaryReminder({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'veganuary_reminders',
        l10n.channelCourse,
        channelDescription:
            l10n.channelCourseDetail,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
        color: kLogoGreen,
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        playSound: true,
        enableVibration: true,
        channelShowBadge: true,
        visibility: NotificationVisibility.public,
        autoCancel: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'veganuary_reminder',
    );
  }

  /// Android: shows a server push received while the app is open (the OS
  /// only displays them in the background). Above the ids of the scheduled
  /// reminders (1000s, 2000, 3000s, 9999).
  Future<void> showPush(
    OpenedPush push, {
    required String title,
    required String body,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'push_notifications',
        l10n.channelPush,
        channelDescription: l10n.channelPushDetail,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
        color: kLogoGreen,
        autoCancel: true,
      ),
    );
    await _notifications.show(
      100000 + push.notificationId % 100000,
      title,
      body,
      details,
      payload: push.toPayload(),
    );
  }

  /// Show an immediate test notification
  Future<void> showTestNotification() async {
    final title = l10n.b12PushTitle;
    final body = l10n.b12PushTest;

    if (kDebugMode) {
      print('Showing immediate test notification');
    }

    final details = _getNotificationDetails(takenAction: false);

    await _notifications.show(
      9999,
      title,
      body,
      details,
      payload: 'test_notification',
    );

    if (kDebugMode) {
      print('Test notification shown');
    }
  }

  /// Check if notifications are enabled
  Future<bool> areNotificationsEnabled() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin =
          _notifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin != null) {
        return await androidPlugin.areNotificationsEnabled() ?? false;
      }
      return true;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return true;
    }
    return true;
  }

  /// Schedule a notification
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    String? payload,
  }) async {
    final details = _getNotificationDetails();

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  /// Schedule a daily notification
  Future<void> scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    String? payload,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    // If the scheduled time is in the past, schedule for tomorrow. From the
    // calendar fields, not with add(): a day added across a clock change is
    // 24h, so the reminder (and every repeat after it) would be an hour off.
    if (scheduledDate.isBefore(now)) {
      scheduledDate = tz.TZDateTime(
          tz.local, now.year, now.month, now.day + 1, hour, minute);
    }

    if (kDebugMode) {
      print('Scheduling daily notification for: $scheduledDate');
    }

    final details = _getNotificationDetails();

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: payload,
    );

    if (kDebugMode) {
      final pending = await getPendingNotifications();
      print('Pending notifications after scheduling: ${pending.length}');
    }
  }

  /// Schedule a weekly notification
  Future<void> scheduleWeeklyNotification({
    required int id,
    required String title,
    required String body,
    required int dayOfWeek, // 1 = Monday, 7 = Sunday
    required int hour,
    required int minute,
    String? payload,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    // Calculate days until target day
    int daysUntilTarget = (dayOfWeek - now.weekday) % 7;
    if (daysUntilTarget == 0) {
      // Same day - check if time has passed
      final todayScheduledTime = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (todayScheduledTime.isBefore(now)) {
        daysUntilTarget = 7; // Schedule for next week
      }
    }

    // From the calendar fields, not with add() (see
    // scheduleDailyNotification): the hour stays put across a clock change.
    final scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + daysUntilTarget,
      hour,
      minute,
    );

    final details = _getNotificationDetails();

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: payload,
    );
  }

  /// Schedule a monthly notification on [dayOfMonth] (1-28: the trigger
  /// repeats on that day number, so months without it would be skipped).
  Future<void> scheduleMonthlyNotification({
    required int id,
    required String title,
    required String body,
    required int dayOfMonth,
    required int hour,
    required int minute,
    String? payload,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduledDate =
        tz.TZDateTime(tz.local, now.year, now.month, dayOfMonth, hour, minute);
    // Already passed this month - schedule for next month
    if (scheduledDate.isBefore(now)) {
      scheduledDate = tz.TZDateTime(
          tz.local, now.year, now.month + 1, dayOfMonth, hour, minute);
    }

    final details = _getNotificationDetails();

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      details,
      androidScheduleMode: await _androidScheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      payload: payload,
    );
  }

  /// Cancel a specific notification
  Future<void> cancelNotification(int id) async {
    await _notifications.cancel(id);
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
  }

  /// Get pending notifications
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return await _notifications.pendingNotificationRequests();
  }
}
