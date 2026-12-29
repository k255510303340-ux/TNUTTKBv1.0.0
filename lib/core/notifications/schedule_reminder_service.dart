import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';

import 'web_notification_bridge_stub.dart'
    if (dart.library.js_interop) 'web_notification_bridge_web.dart';

class ScheduleReminderService {
  ScheduleReminderService._();
  static final ScheduleReminderService instance = ScheduleReminderService._();

  static const _channelId = 'tnut_class_reminders';
  static const _channelName = 'Nhắc lịch học TNUT';
  static const _channelDesc =
      'Thông báo trước giờ vào lớp theo thời khóa biểu TNUT';

  static const String _webProxyBaseUrl = String.fromEnvironment(
    'TNUT_PROXY_URL',
    defaultValue: 'https://tnut-api-proxy.tnuttkb.workers.dev',
  );

  String get _normalizedProxy =>
      _webProxyBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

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
    if (_initialized) return;
    if (kIsWeb) {
      _initialized = true;
      return;
    }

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
    if (kIsWeb) {
      if (!WebNotificationBridge.isSupported) return false;
      final current = WebNotificationBridge.permission;
      if (current == 'granted') return true;
      if (current == 'denied') return false;
      final result = await WebNotificationBridge.requestPermission();
      return result == 'granted';
    }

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

  Future<String> _fetchVapidPublicKey() async {
    final uri = Uri.parse('$_normalizedProxy/push/public-key');
    final res = await http.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('Không lấy được VAPID key (${res.statusCode}).');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final key = decoded['publicKey']?.toString().trim() ?? '';
    if (key.isEmpty) {
      throw Exception('Server chưa cấu hình VAPID_PUBLIC_KEY.');
    }
    return key;
  }

  Future<Map<String, dynamic>> ensureWebPushSubscribed() async {
    final vapidKey = await _fetchVapidPublicKey();
    final subResult = await WebNotificationBridge.subscribeJson(vapidKey);
    if (subResult.subscriptionJson == null) {
      throw Exception(subResult.error ?? 'Không đăng ký được Web Push.');
    }
    return jsonDecode(subResult.subscriptionJson!) as Map<String, dynamic>;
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

  String _reminderKey(ScheduleItem item, DateTime startDt) {
    return '${startDt.toIso8601String()}|${item.subjectCode}|${item.subjectName}|${item.room}';
  }

  ({String title, String body}) _buildPayload(
    ScheduleItem item,
    DateTime startDt,
  ) {
    final hh = startDt.hour.toString().padLeft(2, '0');
    final mm = startDt.minute.toString().padLeft(2, '0');
    final timeRange = item.resolvedTimeRange;
    final timePart = timeRange.isNotEmpty ? ' ($timeRange)' : '';
    return (
      title: 'Sắp vào học ($hh:$mm): ${item.subjectName}',
      body: 'Phòng ${item.room} • ${item.periods}$timePart',
    );
  }

  List<_PlannedReminder> _collectUpcoming(
    List<ScheduleItem> items, {
    required int minutesBefore,
    required int horizonDays,
  }) {
    final now = DateTime.now();
    final limit = now.add(Duration(days: horizonDays));
    final seen = <String>{};
    final upcoming = <_PlannedReminder>[];

    for (final item in items) {
      final startDt = item.resolvedStartDateTime;
      if (startDt == null) continue;

      final triggerDt = startDt.subtract(Duration(minutes: minutesBefore));
      if (!triggerDt.isAfter(now) || startDt.isAfter(limit)) continue;

      final key = _reminderKey(item, startDt);
      if (seen.add(key)) {
        upcoming.add(_PlannedReminder(
          item: item,
          startDt: startDt,
          triggerDt: triggerDt,
        ));
      }
    }

    upcoming.sort((a, b) => a.startDt.compareTo(b.startDt));
    return upcoming.take(50).toList();
  }

  Future<void> cancelAll() async {
    if (kIsWeb) {
      final endpoint = await WebNotificationBridge.unsubscribe();
      if (endpoint != null && endpoint.isNotEmpty) {
        try {
          await http
              .post(
                Uri.parse('$_normalizedProxy/push/unsubscribe'),
                headers: const {'Content-Type': 'application/json'},
                body: jsonEncode({'endpoint': endpoint}),
              )
              .timeout(const Duration(seconds: 15));
        } catch (e) {
          debugPrint('WebPush unsubscribe API failed: $e');
        }
      }
      return;
    }

    await init();
    await _plugin.cancelAll();
  }

  Future<void> showTestNotification({required int minutesBefore}) async {
    if (kIsWeb) {
      if (WebNotificationBridge.isIosNonStandalone ||
          !WebNotificationBridge.isSupported) {
        debugPrint('Web Push không khả dụng trên trình duyệt hiện tại.');
        return;
      }
      final perm = await WebNotificationBridge.requestPermission();
      if (perm != 'granted') {
        debugPrint('Web Push permission: $perm');
        return;
      }
      try {
        final sub = await ensureWebPushSubscribed();
        final res = await http
            .post(
              Uri.parse('$_normalizedProxy/push/test'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'subscription': sub,
                'minutesBefore': minutesBefore,
              }),
            )
            .timeout(const Duration(seconds: 15));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          debugPrint('WebPush test failed (${res.statusCode}): ${res.body}');
        }
      } catch (e) {
        debugPrint('WebPush test error: $e');
      }
      return;
    }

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
    if (kIsWeb) {
      if (!WebNotificationBridge.isSupported ||
          WebNotificationBridge.permission != 'granted') {
        return 0;
      }
      final subJson = await WebNotificationBridge.getExistingSubscriptionJson();
      if (subJson == null) return 0;

      final sub = jsonDecode(subJson) as Map<String, dynamic>;
      final capped = _collectUpcoming(
        items,
        minutesBefore: minutesBefore,
        horizonDays: horizonDays,
      );

      final reminders = capped.map((entry) {
        final payload = _buildPayload(entry.item, entry.startDt);
        return {
          'key':
              '${entry.triggerDt.millisecondsSinceEpoch}|${_reminderKey(entry.item, entry.startDt)}',
          'triggerMs': entry.triggerDt.millisecondsSinceEpoch,
          'startMs': entry.startDt.millisecondsSinceEpoch,
          'title': payload.title,
          'body': payload.body,
        };
      }).toList();

      final res = await http
          .post(
            Uri.parse('$_normalizedProxy/push/sync'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'subscription': sub,
              'enabled': true,
              'minutesBefore': minutesBefore,
              'reminders': reminders,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        throw Exception('Đồng bộ lịch nhắc lỗi (${res.statusCode}): ${res.body}');
      }
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      return (decoded['count'] as num?)?.toInt() ?? reminders.length;
    }

    await init();
    await _plugin.cancelAll();

    final capped = _collectUpcoming(
      items,
      minutesBefore: minutesBefore,
      horizonDays: horizonDays,
    );
    if (capped.isEmpty) return 0;

    final scheduleMode = await _resolveScheduleMode();

    for (var i = 0; i < capped.length; i++) {
      final entry = capped[i];
      final payload = _buildPayload(entry.item, entry.startDt);

      await _plugin.zonedSchedule(
        id: 1000 + i,
        title: payload.title,
        body: payload.body,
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
    final prefs = await SharedPreferences.getInstance();
    var enabled = prefs.getBool(_keyEnabled) ?? false;
    final minutes = prefs.getInt(_keyMinutes) ?? 30;

    if (kIsWeb && enabled) {
      final hasSub =
          await WebNotificationBridge.getExistingSubscriptionJson() != null;
      if (!WebNotificationBridge.isSupported ||
          WebNotificationBridge.permission != 'granted' ||
          !hasSub) {
        enabled = false;
        await prefs.setBool(_keyEnabled, false);
      }
    }

    if (!mounted) return;
    state = state.copyWith(enabled: enabled, minutesBefore: minutes);
  }

  Future<String> setEnabled(bool enabled, List<ScheduleItem> items) async {
    if (!enabled) {
      final prefs = await SharedPreferences.getInstance();
      await ScheduleReminderService.instance.cancelAll();
      await prefs.setBool(_keyEnabled, false);
      state = state.copyWith(enabled: false, scheduledCount: 0);
      return 'Đã tắt nhắc lịch học.';
    }

    if (kIsWeb) {
      if (WebNotificationBridge.isIosNonStandalone) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyEnabled, false);
        state = state.copyWith(enabled: false, scheduledCount: 0);
        return 'Trên iPhone/iPad, hãy bấm Chia sẻ → Thêm vào màn hình chính rồi mở lại từ biểu tượng để bật Web Push.';
      }
      if (!WebNotificationBridge.isSupported) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyEnabled, false);
        state = state.copyWith(enabled: false, scheduledCount: 0);
        return 'Trình duyệt này chưa hỗ trợ Web Push.';
      }

      // Xin quyền ngay để giữ user gesture trên Safari/iOS/Firefox
      final perm = await WebNotificationBridge.requestPermission();
      final prefs = await SharedPreferences.getInstance();
      if (perm != 'granted') {
        await prefs.setBool(_keyEnabled, false);
        state = state.copyWith(enabled: false, scheduledCount: 0);
        if (perm == 'denied') {
          return 'Trình duyệt đang chặn thông báo. Hãy bật lại quyền Thông báo trong cài đặt trang web.';
        }
        return 'Bạn chưa cấp quyền thông báo cho ứng dụng.';
      }

      try {
        await ScheduleReminderService.instance.ensureWebPushSubscribed();
        await prefs.setBool(_keyEnabled, true);
        final count = await ScheduleReminderService.instance.scheduleUpcoming(
          items,
          minutesBefore: state.minutesBefore,
        );
        state = state.copyWith(enabled: true, scheduledCount: count);
        if (count == 0) {
          return 'Đã bật Web Push trước ${state.minutesBefore} phút (chưa có buổi học nào trong 14 ngày tới).';
        }
        return 'Đã bật Web Push cho $count buổi học (trước ${state.minutesBefore} phút). Đóng trình duyệt vẫn nhận thông báo.';
      } catch (e) {
        await prefs.setBool(_keyEnabled, false);
        state = state.copyWith(enabled: false, scheduledCount: 0);
        return 'Không bật được Web Push: $e';
      }
    }

    final prefs = await SharedPreferences.getInstance();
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMinutes, minutes);
    state = state.copyWith(minutesBefore: minutes);

    if (!state.enabled) {
      return 'Đã lưu mốc nhắc trước $minutes phút.';
    }

    try {
      final count = await ScheduleReminderService.instance.scheduleUpcoming(
        items,
        minutesBefore: minutes,
      );
      state = state.copyWith(scheduledCount: count);
      return count == 0
          ? 'Đã đổi mốc nhắc sang $minutes phút (không có buổi học trong 14 ngày tới).'
          : kIsWeb
              ? 'Đã đồng bộ $count lịch Web Push (trước $minutes phút).'
              : 'Đã cập nhật $count lịch nhắc (trước $minutes phút).';
    } catch (e) {
      return 'Đã lưu mốc $minutes phút nhưng chưa đồng bộ được server: $e';
    }
  }

  Future<void> syncIfEnabled(List<ScheduleItem> items) async {
    if (!state.enabled) return;
    try {
      final count = await ScheduleReminderService.instance.scheduleUpcoming(
        items,
        minutesBefore: state.minutesBefore,
      );
      if (mounted) {
        state = state.copyWith(scheduledCount: count);
      }
    } catch (e) {
      debugPrint('syncIfEnabled failed: $e');
    }
  }
}

final reminderSettingsProvider =
    StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  (ref) => ReminderSettingsNotifier(),
);
