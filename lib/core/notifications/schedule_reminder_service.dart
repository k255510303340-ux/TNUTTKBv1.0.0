import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';

class ScheduleReminderService {
  ScheduleReminderService._();
  static final ScheduleReminderService instance = ScheduleReminderService._();

  static const _channelId = 'tnut_class_reminders';
  static const _channelName = 'Nhắc lịch học TNUT';
  static const _channelDesc =
      'Thông báo trước giờ vào lớp theo thời khóa biểu TNUT';

  late final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  NotificationDetails get _notificationDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(),
      );

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );
    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  Future<bool> requestNotificationPermission() async {
    if (kIsWeb) return false;
    await init();

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? true;
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return true;
  }

  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return AndroidScheduleMode.inexactAllowWhileIdle;

    var canExact = await android.canScheduleExactNotifications() ?? false;
    if (!canExact) {
      await android.requestExactAlarmsPermission();
      canExact = await android.canScheduleExactNotifications() ?? false;
    }
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
  }

  Future<void> showTestNotification({required int minutesBefore}) async {
    if (kIsWeb) return;
    await init();
    await requestNotificationPermission();
    await _plugin.show(
      id: 999999,
      title: 'Nhắc lịch học TNUT đang hoạt động',
      body: 'App sẽ tự nhắc trước $minutesBefore phút khi sắp đến giờ vào lớp.',
      notificationDetails: _notificationDetails,
    );
  }

  Future<int> scheduleUpcoming(
    List<ScheduleItem> items, {
    required int minutesBefore,
    int horizonDays = 14,
  }) async {
    if (kIsWeb) return 0;
    await init();
    await _plugin.cancelAll();

    final now = DateTime.now();
    final limit = now.add(Duration(days: horizonDays));
    final seen = <String>{};
    final upcoming = <_PlannedReminder>[];

    for (final item in items) {
      final startDt = item.resolvedStartDateTime;
      if (startDt == null) continue;

      final triggerDt = startDt.subtract(Duration(minutes: minutesBefore));
      if (!triggerDt.isAfter(now) || startDt.isAfter(limit)) continue;

      final key =
          '${startDt.toIso8601String()}|${item.subjectCode}|${item.subjectName}|${item.room}';
      if (seen.add(key)) {
        upcoming.add(_PlannedReminder(
          item: item,
          startDt: startDt,
          triggerDt: triggerDt,
        ));
      }
    }

    upcoming.sort((a, b) => a.startDt.compareTo(b.startDt));
    final capped = upcoming.take(50).toList();
    if (capped.isEmpty) return 0;

    final scheduleMode = await _resolveScheduleMode();

    for (var i = 0; i < capped.length; i++) {
      final entry = capped[i];
      final hh = entry.startDt.hour.toString().padLeft(2, '0');
      final mm = entry.startDt.minute.toString().padLeft(2, '0');
      final timeRange = entry.item.resolvedTimeRange;
      final timePart = timeRange.isNotEmpty ? ' ($timeRange)' : '';

      await _plugin.zonedSchedule(
        id: 1000 + i,
        title: 'Sắp vào học ($hh:$mm): ${entry.item.subjectName}',
        body: 'Phòng ${entry.item.room} • ${entry.item.periods}$timePart',
        scheduledDate: tz.TZDateTime.from(entry.triggerDt, tz.local),
        notificationDetails: _notificationDetails,
        androidScheduleMode: scheduleMode,
      );
    }

    return capped.length;
  }
}

class _PlannedReminder {
  final ScheduleItem item;
  final DateTime startDt;
  final DateTime triggerDt;

  const _PlannedReminder({
    required this.item,
    required this.startDt,
    required this.triggerDt,
  });
}

class ReminderSettings {
  final bool enabled;
  final int minutesBefore;
  final int scheduledCount;

  const ReminderSettings({
    this.enabled = false,
    this.minutesBefore = 30,
    this.scheduledCount = 0,
  });

  ReminderSettings copyWith({
    bool? enabled,
    int? minutesBefore,
    int? scheduledCount,
  }) {
    return ReminderSettings(
      enabled: enabled ?? this.enabled,
      minutesBefore: minutesBefore ?? this.minutesBefore,
      scheduledCount: scheduledCount ?? this.scheduledCount,
    );
  }
}

class ReminderSettingsNotifier extends StateNotifier<ReminderSettings> {
  static const _keyEnabled = 'tnut_reminder_enabled';
  static const _keyMinutes = 'tnut_reminder_minutes';

  ReminderSettingsNotifier() : super(const ReminderSettings()) {
    _load();
  }

  Future<void> _load() async {
    if (kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_keyEnabled) ?? false;
    final minutes = prefs.getInt(_keyMinutes) ?? 30;
    if (!mounted) return;
    state = state.copyWith(enabled: enabled, minutesBefore: minutes);
  }

  Future<String> setEnabled(bool enabled, List<ScheduleItem> items) async {
    if (kIsWeb) return 'Nhắc lịch học nền chưa hỗ trợ trên bản Web/PWA.';
    final prefs = await SharedPreferences.getInstance();

    if (!enabled) {
      await ScheduleReminderService.instance.cancelAll();
      await prefs.setBool(_keyEnabled, false);
      state = state.copyWith(enabled: false, scheduledCount: 0);
      return 'Đã tắt nhắc lịch học.';
    }

    final granted =
        await ScheduleReminderService.instance.requestNotificationPermission();
    if (!granted) {
      await prefs.setBool(_keyEnabled, false);
      state = state.copyWith(enabled: false, scheduledCount: 0);
      return 'Bạn chưa cấp quyền thông báo cho ứng dụng.';
    }

    await prefs.setBool(_keyEnabled, true);
    final count = await ScheduleReminderService.instance.scheduleUpcoming(
      items,
      minutesBefore: state.minutesBefore,
    );
    state = state.copyWith(enabled: true, scheduledCount: count);

    if (count == 0) {
      return 'Đã bật nhắc trước ${state.minutesBefore} phút (chưa có buổi học nào trong 14 ngày tới).';
    }
    return 'Đã đặt lịch nhắc cho $count buổi học (trước ${state.minutesBefore} phút).';
  }

  Future<String> setMinutesBefore(
    int minutes,
    List<ScheduleItem> items,
  ) async {
    if (kIsWeb) return 'Nhắc lịch học nền chưa hỗ trợ trên bản Web/PWA.';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMinutes, minutes);
    state = state.copyWith(minutesBefore: minutes);

    if (!state.enabled) {
      return 'Đã lưu mốc nhắc trước $minutes phút.';
    }

    final count = await ScheduleReminderService.instance.scheduleUpcoming(
      items,
      minutesBefore: minutes,
    );
    state = state.copyWith(scheduledCount: count);
    return count == 0
        ? 'Đã đổi mốc nhắc sang $minutes phút (không có buổi học trong 14 ngày tới).'
        : 'Đã cập nhật $count lịch nhắc (trước $minutes phút).';
  }

  Future<void> syncIfEnabled(List<ScheduleItem> items) async {
    if (kIsWeb || !state.enabled) return;
    final count = await ScheduleReminderService.instance.scheduleUpcoming(
      items,
      minutesBefore: state.minutesBefore,
    );
    if (mounted) {
      state = state.copyWith(scheduledCount: count);
    }
  }
}

final reminderSettingsProvider =
    StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  (ref) => ReminderSettingsNotifier(),
);
