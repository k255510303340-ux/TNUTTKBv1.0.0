import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageKeys {
  StorageKeys._();

  static const String accessToken = 'tnut_access_token';
  static const String studentId = 'tnut_student_id';
  static const String savedUsername = 'saved_username';
  static const String savedPassword = 'saved_password';
  static const String rememberMe = 'tnut_remember_me';
  static const String isDemoMode = 'tnut_is_demo_mode';
  static const String studentName = 'student_name';
}

class SecureStorage {
  final FlutterSecureStorage _storage;

  SecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> delete(String key) => _storage.delete(key: key);
}
