import 'dart:convert';
import 'dart:js_interop';

@JS('tnutPush')
external _TnutPush? get _tnutPush;

extension type _TnutPush(JSObject _) implements JSObject {
  external JSBoolean isSupported();
  external JSBoolean isIosNonStandalone();
  external JSString getPermission();
  external JSPromise<JSString> requestPermission();
  external JSPromise<JSString> getExistingSubscriptionJson();
  external JSPromise<JSString> subscribeJson(JSString vapidPublicKey);
  external JSPromise<JSString> unsubscribe();
}

class WebNotificationBridge {
  static bool get isSupported {
    final api = _tnutPush;
    if (api == null) return false;
    try {
      return api.isSupported().toDart;
    } catch (_) {
      return false;
    }
  }

  static bool get isIosNonStandalone {
    final api = _tnutPush;
    if (api == null) return false;
    try {
      return api.isIosNonStandalone().toDart;
    } catch (_) {
      return false;
    }
  }

  static String get permission {
    final api = _tnutPush;
    if (api == null) return 'unsupported';
    try {
      return api.getPermission().toDart;
    } catch (_) {
      return 'unsupported';
    }
  }

  static Future<String> requestPermission() async {
    final api = _tnutPush;
    if (api == null) return 'unsupported';
    try {
      final res = await api.requestPermission().toDart;
      return res.toDart;
    } catch (_) {
      return permission;
    }
  }

  static Future<String?> getExistingSubscriptionJson() async {
    final api = _tnutPush;
    if (api == null) return null;
    try {
      final raw = (await api.getExistingSubscriptionJson().toDart).toDart;
      return raw.isEmpty ? null : raw;
    } catch (_) {
      return null;
    }
  }

  static Future<({String? subscriptionJson, String? error})> subscribeJson(
    String vapidPublicKey,
  ) async {
    final api = _tnutPush;
    if (api == null) {
      return (subscriptionJson: null, error: 'Thiếu cầu nối window.tnutPush.');
    }
    try {
      final raw = (await api.subscribeJson(vapidPublicKey.toJS).toDart).toDart;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['ok'] == true && decoded['subscription'] != null) {
        return (
          subscriptionJson: jsonEncode(decoded['subscription']),
          error: null,
        );
      }
      return (
        subscriptionJson: null,
        error: decoded['error']?.toString() ?? 'Không đăng ký được Web Push.',
      );
    } catch (e) {
      return (subscriptionJson: null, error: e.toString());
    }
  }

  static Future<String?> unsubscribe() async {
    final api = _tnutPush;
    if (api == null) return null;
    try {
      final raw = (await api.unsubscribe().toDart).toDart;
      return raw.isEmpty ? null : raw;
    } catch (_) {
      return null;
    }
  }
}
