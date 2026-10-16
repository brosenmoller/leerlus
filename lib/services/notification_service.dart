import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Outcome of asking the OS for notification permission.
enum NotifPermission {
  /// Granted — notifications will be shown.
  granted,

  /// Denied this time, but the system dialog can still be shown again later.
  denied,

  /// Denied permanently ("don't ask again"). The system dialog will no longer
  /// appear; the only way back is the app-settings screen ([openSettings]).
  permanentlyDenied,

  /// Notifications aren't supported on this platform.
  unsupported,
}

class NotificationService {
  NotificationService._internal();
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _supported = false;

  bool get isSupported => _supported;

  /// The most recent failure from init/scheduling, for display in the UI.
  /// Failures used to be swallowed silently, which hid why reminders never
  /// fired on release builds.
  String? lastError;

  /// The old single repeating reminder. Only cancelled now, so an upgrade
  /// doesn't leave it firing alongside the one-shot ones.
  static const _legacyReminderId = 0;
  static const _testId = 1;

  /// The reminder is a run of one-shot notifications, one per day, with ids
  /// `_reminderBaseId + dayOffset`. A repeating notification can't skip a
  /// day: on Android the plugin ignores the date it is given whenever
  /// `matchDateTimeComponents` is set and fires at the next matching time,
  /// so it went off even on days the streak was already extended.
  static const _reminderBaseId = 100;

  /// How many days ahead are scheduled. The window is rebuilt on every app
  /// start and every study session, so it only runs out if the app goes
  /// unopened for this long.
  static const reminderWindowDays = 30;
  static const _icon = '@drawable/ic_launcher_monochrome';
  static const _channelPrefix = 'streak_reminder';
  // Shown in the system's notification settings, so it follows the app language.
  String get _channelName => SettingsService().l10n.notificationChannelName;
  String get _channelDescription =>
      SettingsService().l10n.notificationChannelDescription;

  /// Sound/vibration are locked into a channel when it's first created, so each
  /// combination needs its own channel id. The reminder is always high
  /// importance (heads-up — pops up at the top of the screen).
  String _channelIdFor({required bool sound, required bool vibration}) =>
      '${_channelPrefix}_s${sound ? 1 : 0}_v${vibration ? 1 : 0}';

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      tz_data.initializeTimeZones();

      const android = AndroidInitializationSettings(_icon);
      const linux = LinuxInitializationSettings(defaultActionName: 'Open');
      const settings = InitializationSettings(android: android, linux: linux);
      await _plugin.initialize(settings);
      _supported = Platform.isAndroid || Platform.isLinux;
    } catch (e, st) {
      _supported = false;
      _recordError('init', e, st);
    }
  }

  /// Whether the OS currently allows this app to post notifications.
  ///
  /// This reflects the *live* OS state, so it catches the case where the
  /// in-app reminder toggle is on but the user later revoked the permission
  /// (in which case scheduled notifications are silently dropped).
  Future<bool> hasPermission() async {
    if (!_supported) return false;
    if (!Platform.isAndroid) return true;
    try {
      final impl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await impl?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Requests POST_NOTIFICATIONS permission on Android 13+, reporting whether
  /// the request was permanently denied so the caller can route the user to
  /// the app-settings screen.
  ///
  /// On Android 13+ the system permission dialog only appears the first time
  /// (or two). After the user dismisses/denies it, further requests resolve
  /// immediately to [NotifPermission.permanentlyDenied] without showing
  /// anything — the user must re-enable it from the app's settings page via
  /// [openSettings].
  Future<NotifPermission> ensurePermission() async {
    if (!_supported) return NotifPermission.unsupported;
    if (!Platform.isAndroid) return NotifPermission.granted;
    try {
      if (await hasPermission()) return NotifPermission.granted;
      final status = await Permission.notification.request();
      if (status.isGranted) return NotifPermission.granted;
      if (status.isPermanentlyDenied) return NotifPermission.permanentlyDenied;
      return NotifPermission.denied;
    } catch (_) {
      return NotifPermission.denied;
    }
  }

  /// Opens the system settings page for this app so the user can manually
  /// grant notification permission after a permanent denial.
  Future<void> openSettings() => openAppSettings();

  /// Whether the OS will currently deliver *exact* alarms. On Android 12+
  /// (API 31+) exact alarms are gated behind a permission; if it isn't held,
  /// scheduling with [AndroidScheduleMode.exactAllowWhileIdle] throws, so we
  /// fall back to inexact instead of silently failing. With `USE_EXACT_ALARM`
  /// in the manifest this returns true without any user action.
  Future<bool> _canScheduleExact() async {
    if (!Platform.isAndroid) return true;
    try {
      final impl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await impl?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Creates the channel matching the requested [sound]/[vibration] settings
  /// and removes any stale reminder channels (including the legacy bare-id one)
  /// so the user only ever sees a single "Daily Reminder" channel in system
  /// settings. Each channel id always maps to identical settings, so deleting
  /// and later recreating one is safe.
  Future<void> _ensureChannel(
      {required bool sound, required bool vibration}) async {
    if (!Platform.isAndroid) return;
    final impl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (impl == null) return;

    final id = _channelIdFor(sound: sound, vibration: vibration);
    await impl.createNotificationChannel(AndroidNotificationChannel(
      id,
      _channelName,
      description: _channelDescription,
      importance: Importance.high, // heads-up: pops at the top of the screen
      playSound: sound,
      enableVibration: vibration,
    ));

    final existing = await impl.getNotificationChannels();
    if (existing == null) return;
    for (final c in existing) {
      if (c.id != id && c.id.startsWith(_channelPrefix)) {
        await impl.deleteNotificationChannel(c.id);
      }
    }
  }

  void _recordError(String where, Object e, StackTrace st) {
    lastError = '$e';
    debugPrint('NotificationService.$where failed: $e\n$st');
  }

  NotificationDetails _details({required bool sound, required bool vibration}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelIdFor(sound: sound, vibration: vibration),
          _channelName,
          channelDescription: _channelDescription,
          icon: _icon,
          importance: Importance.high,
          priority: Priority.high,
          playSound: sound,
          enableVibration: vibration,
        ),
        linux: const LinuxNotificationDetails(),
      );

  /// Schedules one-shot notification [id] at [when] (any time zone).
  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required bool sound,
    required bool vibration,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details(sound: sound, vibration: vibration),
      androidScheduleMode: await _canScheduleExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// Cancels any existing reminders and schedules one at [hour]:[minute] (local
  /// time) for each of the next [reminderWindowDays] days. [sound] and
  /// [vibration] control the reminder channel (both off = a silent heads-up).
  /// Set [skipToday] when the streak was already extended today, so today's
  /// reminder is left out. Returns false (and sets [lastError]) on failure.
  Future<bool> rescheduleReminder({
    required int hour,
    required int minute,
    required String title,
    required String body,
    required bool sound,
    required bool vibration,
    bool skipToday = false,
  }) async {
    if (!_supported) return false;
    try {
      await _cancelReminders();
      await _ensureChannel(sound: sound, vibration: vibration);

      // Built per day from local components, so each one lands on the right
      // wall-clock time across DST changes.
      final now = DateTime.now();
      for (var day = 0; day < reminderWindowDays; day++) {
        if (day == 0 && skipToday) continue;
        final local =
            DateTime(now.year, now.month, now.day + day, hour, minute);
        if (!local.isAfter(now)) continue;
        await _schedule(
          id: _reminderBaseId + day,
          title: title,
          body: body,
          when: tz.TZDateTime.from(local.toUtc(), tz.UTC),
          sound: sound,
          vibration: vibration,
        );
      }
      lastError = null;
      return true;
    } catch (e, st) {
      _recordError('rescheduleReminder', e, st);
      return false;
    }
  }

  Future<void> _cancelReminders() async {
    await _plugin.cancel(_legacyReminderId);
    for (var day = 0; day < reminderWindowDays; day++) {
      await _plugin.cancel(_reminderBaseId + day);
    }
  }

  /// Shows a notification now and schedules a second one a minute out through
  /// the same path as the daily reminder, so the user can check on-device that
  /// both delivery and scheduling work. Returns null on success, else the error.
  Future<String?> sendTestNotification({
    required String title,
    required String body,
    required bool sound,
    required bool vibration,
  }) async {
    if (!_supported) return lastError ?? 'Notifications are not supported';
    try {
      await _ensureChannel(sound: sound, vibration: vibration);
      await _plugin.show(
          _testId, title, body, _details(sound: sound, vibration: vibration));
      await _schedule(
        id: _testId + 1,
        title: title,
        body: body,
        when: tz.TZDateTime.now(tz.UTC).add(const Duration(minutes: 1)),
        sound: sound,
        vibration: vibration,
      );
      final pending = await _plugin.pendingNotificationRequests();
      if (!pending.any((p) => p.id == _testId + 1)) {
        return 'Scheduled notification was not registered';
      }
      return null;
    } catch (e, st) {
      _recordError('sendTestNotification', e, st);
      return '$e';
    }
  }

  Future<void> cancelReminder() async {
    if (!_supported) return;
    try {
      await _cancelReminders();
    } catch (e, st) {
      _recordError('cancelReminder', e, st);
    }
  }
}
