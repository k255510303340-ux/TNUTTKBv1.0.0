class WebNotificationBridge {
  static bool get isSupported => false;

  static bool get isIosNonStandalone => false;

  static String get permission => 'unsupported';

  static Future<String> requestPermission() async => 'unsupported';

  static Future<String?> getExistingSubscriptionJson() async => null;

  static Future<({String? subscriptionJson, String? error})> subscribeJson(
    String vapidPublicKey,
  ) async =>
      (subscriptionJson: null, error: 'Unsupported');

  static Future<String?> unsubscribe() async => null;
}
