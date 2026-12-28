import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';

typedef _JsonMap = Map<String, dynamic>;

class TnutUser {
  final String studentId;
  final String fullName;
  final String accessToken;
  final bool isDemo;

  const TnutUser({
    required this.studentId,
    required this.fullName,
    required this.accessToken,
    this.isDemo = false,
  });
}

class AuthRepository {
  final TnutApiClient _client;
  final SecureStorage _storage;

  const AuthRepository({
    required TnutApiClient client,
    required SecureStorage storage,
  })  : _client = client,
        _storage = storage;

  static _JsonMap? _decodeBody(dynamic raw) {
    if (raw is _JsonMap) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static String _pickNonEmpty(
    List<_JsonMap> maps,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      for (final map in maps) {
        final value = map[key];
        if (value != null) {
          final text = value.toString().trim();
          if (text.isNotEmpty) return text;
        }
      }
    }
    return fallback;
  }

  Future<TnutUser> login({
    required String studentId,
    required String password,
    required bool rememberMe,
    required bool demoMode,
  }) async {
    final cleanId = studentId.trim();

    if (demoMode) {
      await Future.delayed(const Duration(milliseconds: 500));
      final demoUser = TnutUser(
        studentId: cleanId.toUpperCase(),
        fullName: 'Sinh viên TNUT (Mẫu)',
        accessToken: 'demo_token',
        isDemo: true,
      );
      await _persist(
        demoUser,
        loginUsername: cleanId,
        password: password,
        rememberMe: rememberMe,
      );
      return demoUser;
    }

    try {
      final path = TnutConfig.fullPath(TnutConfig.loginPath);
      final payload = {
        'username': cleanId,
        'password': password,
        'grant_type': 'password',
      };

      final response = TnutConfig.useFormUrlEncodedLogin
          ? await _client.postForm(path, payload)
          : await _client.postJson(path, {
              'username': cleanId,
              'password': password,
            });

      final body = _decodeBody(response.data);
      if (body == null) {
        throw const TnutException(
          'Phản hồi đăng nhập từ TNUT không đúng định dạng JSON. Hãy kiểm tra lại F12 Network.',
        );
      }

      final nested = body['data'] is Map
          ? Map<String, dynamic>.from(body['data'] as Map)
          : body;
      final maps = [body, nested];

      final token = _pickNonEmpty(maps, const ['access_token', 'token']);
      if (token.isEmpty) {
        final msg = _pickNonEmpty(
          maps,
          const ['message', 'error_description', 'error'],
          fallback: 'Đăng nhập không nhận được token từ máy chủ TNUT.',
        );
        throw TnutException(msg);
      }

      final resolvedId = _pickNonEmpty(
        maps,
        const ['userName', 'ma_sv', 'username', 'MaSV'],
        fallback: cleanId,
      );

      final fullName = _pickNonEmpty(
        maps,
        const [
          'name',
          'ho_ten',
          'ten_sv',
          'ho_ten_sv',
          'full_name',
          'fullName',
          'hoTen',
          'TenDayDu',
          'ten_day_du',
        ],
        fallback: resolvedId,
      );

      final user = TnutUser(
        studentId: resolvedId,
        fullName: fullName,
        accessToken: token,
        isDemo: false,
      );

      await _persist(
        user,
        loginUsername: cleanId,
        password: password,
        rememberMe: rememberMe,
      );
      return user;
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<void> _persist(
    TnutUser user, {
    required String loginUsername,
    required String password,
    required bool rememberMe,
  }) async {
    await _storage.write(StorageKeys.accessToken, user.accessToken);
    await _storage.write(StorageKeys.studentId, user.studentId);
    await _storage.write(StorageKeys.studentName, user.fullName);
    await _storage.write(StorageKeys.rememberMe, rememberMe.toString());
    await _storage.write(StorageKeys.isDemoMode, user.isDemo.toString());

    if (rememberMe && !user.isDemo) {
      await _storage.write(StorageKeys.savedUsername, loginUsername);
      await _storage.write(StorageKeys.savedPassword, password);
    } else if (!rememberMe) {
      await _storage.delete(StorageKeys.savedUsername);
      await _storage.delete(StorageKeys.savedPassword);
    }
  }

  Future<TnutUser?> restoreSession() async {
    final token = await _storage.read(StorageKeys.accessToken);
    final studentId = await _storage.read(StorageKeys.studentId);
    if (token == null ||
        token.isEmpty ||
        studentId == null ||
        studentId.isEmpty) {
      return null;
    }
    final name = await _storage.read(StorageKeys.studentName) ?? studentId;
    final isDemo = (await _storage.read(StorageKeys.isDemoMode)) == 'true';
    return TnutUser(
      studentId: studentId,
      fullName: name,
      accessToken: token,
      isDemo: isDemo,
    );
  }

  Future<({String studentId, String password, bool rememberMe})>
      loadSavedCredentials() async {
    final remember = (await _storage.read(StorageKeys.rememberMe)) == 'true';
    final savedUser = (await _storage.read(StorageKeys.savedUsername)) ?? '';
    final studentId = savedUser.trim().isNotEmpty
        ? savedUser.trim()
        : (await _storage.read(StorageKeys.studentId) ?? '');
    final password =
        remember ? (await _storage.read(StorageKeys.savedPassword) ?? '') : '';
    return (studentId: studentId, password: password, rememberMe: remember);
  }

  Future<void> logout() async {
    await _client.clearSession();
    final remember = (await _storage.read(StorageKeys.rememberMe)) == 'true';
    if (!remember) {
      await _storage.delete(StorageKeys.savedUsername);
      await _storage.delete(StorageKeys.savedPassword);
    }
  }
}
