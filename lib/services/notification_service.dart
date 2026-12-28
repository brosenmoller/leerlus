import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:leerlus/services/settings_service.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

enum NotifPermission {
  granted,

  /// The system dialog can still be shown again.
  denied,

  /// The system dialog no longer appears; only [openSettings] helps.
  permanentlyDenied,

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

  /// The last init or scheduling failure, shown in the UI.
  String? lastError;

  /// The old repeating reminder, only cancelled now.
  static const _legacyReminderId = 0;
  static const _testId = 1;

  /// One-shot notifications with ids `_reminderBaseId + dayOffset`. A repeating
  /// one cannot skip a day: on Android the plugin ignores the given date when
  /// `matchDateTimeComponents` is set.
  static const _reminderBaseId = 100;

  /// Days scheduled ahead. Rebuilt on every app start and session.
  static const reminderWindowDays = 30;
  static const _icon = '@drawable/ic_launcher_monochrome';
  static const _channelPrefix = 'streak_reminder';
  // Shown in the system settings.
  String get _channelName => SettingsService().l10n.notificationChannelName;
  String get _channelDescription =>
      SettingsService().l10n.notificationChannelDescription;

  /// A channel's sound and vibration are fixed at creation, so each combination
  /// has its own id.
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

  /// The live system state. Without permission, notifications are silently
  /// dropped.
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

  /// Requests POST_NOTIFICATIONS (Android 13+). After a denial or two the
  /// system stops showing the dialog and answers
  /// [NotifPermission.permanentlyDenied] at once.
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

  Future<void> openSettings() => openAppSettings();

  /// Android 12+ may withhold exact alarms, and scheduling one then throws.
  /// Always true with `USE_EXACT_ALARM` in the manifest.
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

  /// Creates the channel for these settings and removes the others, so only one
  /// shows in the system settings.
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
      importance: Importance.high, // heads-up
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

  /// [when] may be in any time zone.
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

  /// Replaces the reminders with one at [hour]:[minute] local time for each of
  /// the next [reminderWindowDays] days. Returns false and sets [lastError] on
  /// failure.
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

      // Built from local components, so DST changes do not shift the time.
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

  /// Shows a notification now and schedules another a minute out, to test both
  /// paths. Returns null on success, else the error.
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
