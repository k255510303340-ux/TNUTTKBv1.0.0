import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';

class TnutException implements Exception {
  final String message;
  final int? statusCode;

  const TnutException(this.message, {this.statusCode});

  @override
  String toString() => message;

  static TnutException fromDio(DioException e) {
    final host = e.requestOptions.uri.host.isNotEmpty
        ? e.requestOptions.uri.host
        : 'máy chủ trường';

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return TnutException(
          'Kết nối tới $host quá thời gian chờ. Vui lòng thử lại.',
        );
      case DioExceptionType.connectionError:
        return TnutException(
          'Không kết nối được $host. Kiểm tra mạng Wi-Fi/4G.',
        );
      case DioExceptionType.badCertificate:
        return const TnutException(
          'Chứng chỉ SSL của web trường không hợp lệ trên thiết bị này.',
        );
      case DioExceptionType.cancel:
        return const TnutException('Yêu cầu đã bị hủy.');
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode;
        final path = e.requestOptions.path;
        final serverMsg = _extractMessage(e.response?.data);
        if (code == 400) {
          return TnutException(
            serverMsg ??
                'Sai MSSV/mật khẩu hoặc sai định dạng dữ liệu gửi lên ($path).',
            statusCode: code,
          );
        }
        if (code == 401) {
          return TnutException(
            serverMsg ?? 'Phiên đăng nhập hết hạn hoặc sai tài khoản.',
            statusCode: code,
          );
        }
        if (code == 404) {
          return TnutException(
            'Không tìm thấy API "$path" (404) trên $host.',
            statusCode: code,
          );
        }
        if (code != null && code >= 500) {
          return TnutException(
            'Máy chủ $host đang bận hoặc bảo trì ($code).',
            statusCode: code,
          );
        }
        return TnutException(
          serverMsg ?? 'Lỗi máy chủ ($code) tại $path.',
          statusCode: code,
        );
      default:
        return const TnutException('Đã xảy ra lỗi kết nối không xác định.');
    }
  }

  static String? _extractMessage(dynamic data) {
    if (data is Map) {
      final raw = data['message'] ?? data['error_description'] ?? data['error'];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    }
    return null;
  }
}

class TnutApiClient {
  static const String _retryExtraKey = '_retried_after_relogin';
  static const Duration _proactiveSkipWindow = Duration(seconds: 15);
  static const String _webProxyBaseUrl = String.fromEnvironment(
    'TNUT_PROXY_URL',
    defaultValue: 'https://tnut-api-proxy.tnuttkb.workers.dev',
  );
  static const String _tnutPortalHost = 'portal.tnut.edu.vn';

  final SecureStorage storage;
  final CookieJar cookieJar;
  final String Function()? _baseUrlProvider;
  Future<bool> Function()? onSessionExpiredReLogin;
  late final Dio dio;

  Future<bool>? _reloginFuture;
  DateTime? _lastReloginOkAt;

  TnutApiClient({
    required this.storage,
    CookieJar? cookieJar,
    String Function()? baseUrlProvider,
    this.onSessionExpiredReLogin,
  })  : cookieJar = cookieJar ?? CookieJar(),
        _baseUrlProvider = baseUrlProvider {
    final initialBase = _normalizeBaseUrl(_baseUrlProvider?.call());
    dio = Dio(
      BaseOptions(
        baseUrl: initialBase,
        connectTimeout: TnutConfig.connectTimeout,
        receiveTimeout: TnutConfig.receiveTimeout,
        headers: const {
          'Accept': 'application/json',
        },
      ),
    );

    if (!kIsWeb) {
      dio.interceptors.add(CookieManager(this.cookieJar));
    }

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final currentBase = _normalizeBaseUrl(_baseUrlProvider?.call());
          dio.options.baseUrl = currentBase;

          final isAbsolute = options.path.startsWith('http://') ||
              options.path.startsWith('https://');
          if (isAbsolute) {
            options.path = _rewriteAbsoluteUrlForWeb(options.path);
          } else {
            options.baseUrl = currentBase;
          }

          // Không đính kèm token cũ đã hết hạn vào request đăng nhập
          if (_isAuthPath(options)) {
            options.headers.remove('Authorization');
            options.headers.remove('authorization');
            return handler.next(options);
          }

          if (_isSameHost(options, currentBase)) {
            var token = await storage.read(StorageKeys.accessToken);
            final alreadyRetried = options.extra[_retryExtraKey] == true;
            final recentlyRefreshed = _lastReloginOkAt != null &&
                DateTime.now().difference(_lastReloginOkAt!) <
                    _proactiveSkipWindow;

            // Chủ động gia hạn nếu JWT đã/sắp hết hạn (30s) để tránh tốn 1 vòng lỗi 401
            if (!alreadyRetried &&
                !recentlyRefreshed &&
                onSessionExpiredReLogin != null &&
                token != null &&
                token.isNotEmpty &&
                _isJwtExpiredOrExpiringSoon(token)) {
              final isDemo =
                  (await storage.read(StorageKeys.isDemoMode)) == 'true';
              if (!isDemo) {
                options.extra[_retryExtraKey] = true;
                final ok = await reLoginAndRetry();
                if (ok) {
                  token = await storage.read(StorageKeys.accessToken);
                }
              }
            }

            if (token != null && token.isNotEmpty) {
              options.headers.remove('authorization');
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onResponse: (response, handler) async {
          final req = response.requestOptions;
          final currentBase = _normalizeBaseUrl(_baseUrlProvider?.call());
          final alreadyRetried = req.extra[_retryExtraKey] == true;

          // Bắt cả các phản hồi HTTP 200 nhưng payload báo hết phiên ("expired" / code 401)
          if (!_isAuthPath(req) &&
              _isSameHost(req, currentBase) &&
              !alreadyRetried &&
              onSessionExpiredReLogin != null &&
              looksLikeSessionExpired(response.data)) {
            final isDemo =
                (await storage.read(StorageKeys.isDemoMode)) == 'true';
            if (!isDemo) {
              req.extra[_retryExtraKey] = true;
              final ok = await reLoginAndRetry();
              if (ok) {
                final token = await storage.read(StorageKeys.accessToken);
                if (token != null && token.isNotEmpty) {
                  req.headers.remove('authorization');
                  req.headers['Authorization'] = 'Bearer $token';
                }
                try {
                  final retryRes = await dio.fetch<dynamic>(req);
                  return handler.resolve(retryRes);
                } catch (retryErr) {
                  if (retryErr is DioException) {
                    return handler.reject(retryErr);
                  }
                }
              }
            }
          }
          return handler.next(response);
        },
        onError: (error, handler) async {
          final status = error.response?.statusCode;
          final req = error.requestOptions;
          final currentBase = _normalizeBaseUrl(_baseUrlProvider?.call());
          final alreadyRetried = req.extra[_retryExtraKey] == true;

          if (!_isAuthPath(req) &&
              _isSameHost(req, currentBase) &&
              !alreadyRetried &&
              (status == 401 || status == 403) &&
              onSessionExpiredReLogin != null) {
            final isDemo =
                (await storage.read(StorageKeys.isDemoMode)) == 'true';
            if (!isDemo) {
              req.extra[_retryExtraKey] = true;
              final ok = await reLoginAndRetry();
              if (ok) {
                final token = await storage.read(StorageKeys.accessToken);
                if (token != null && token.isNotEmpty) {
                  req.headers.remove('authorization');
                  req.headers['Authorization'] = 'Bearer $token';
                }
                try {
                  final retryRes = await dio.fetch<dynamic>(req);
                  return handler.resolve(retryRes);
                } catch (retryErr) {
                  return handler.next(
                    retryErr is DioException ? retryErr : error,
                  );
                }
              }
            }
          }
          return handler.next(error);
        },
      ),
    );

    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          request: true,
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
        ),
      );
    }
  }

  String get _normalizedWebProxy =>
      _webProxyBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  String _normalizeBaseUrl(String? raw) {
    final clean = (raw ?? '').trim().replaceAll(RegExp(r'/+$'), '');
    final resolved = clean.isEmpty ? TnutConfig.baseUrl : clean;
    if (kIsWeb) {
      final proxy = _normalizedWebProxy;
      final host = Uri.tryParse(resolved)?.host.toLowerCase();
      if (proxy.isNotEmpty && host == _tnutPortalHost) {
        return proxy;
      }
    }
    return resolved;
  }

  String _rewriteAbsoluteUrlForWeb(String rawUrl) {
    if (!kIsWeb) return rawUrl;
    final proxy = _normalizedWebProxy;
    if (proxy.isEmpty) return rawUrl;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme) return rawUrl;
    if (uri.host.toLowerCase() != _tnutPortalHost) return rawUrl;
    final query = uri.hasQuery ? '?${uri.query}' : '';
    final fragment = uri.hasFragment ? '#${uri.fragment}' : '';
    return '$proxy${uri.path}$query$fragment';
  }

  bool _isAuthPath(RequestOptions req) {
    final path = req.path.toLowerCase();
    final loginPath = TnutConfig.loginPath.toLowerCase();
    return path.contains(loginPath) || path.contains('/auth/login');
  }

  bool _isSameHost(RequestOptions req, String currentBase) {
    final activeHost = Uri.tryParse(currentBase)?.host ?? '';
    final targetHost = req.uri.host;
    return activeHost.isEmpty ||
        targetHost.isEmpty ||
        targetHost.toLowerCase() == activeHost.toLowerCase();
  }

  static bool _isJwtExpiredOrExpiringSoon(
    String token, {
    Duration leeway = const Duration(seconds: 30),
  }) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is! Map) return false;
      final exp = payload['exp'];
      if (exp is! num) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(
        (exp * 1000).round(),
        isUtc: true,
      );
      return !DateTime.now().toUtc().add(leeway).isBefore(expiry);
    } catch (_) {
      return false;
    }
  }

  void updateBaseUrl(String baseUrl) {
    dio.options.baseUrl = _normalizeBaseUrl(baseUrl);
  }

  /// Chạy đúng 1 lượt re-login cho mọi request đang chờ.
  Future<bool> reLoginAndRetry() {
    final existing = _reloginFuture;
    if (existing != null) return existing;

    final future = () async {
      try {
        final ok =
            await (onSessionExpiredReLogin?.call() ?? Future.value(false));
        if (ok) {
          _lastReloginOkAt = DateTime.now();
        }
        return ok;
      } catch (_) {
        return false;
      } finally {
        _reloginFuture = null;
      }
    }();

    _reloginFuture = future;
    return future;
  }

  /// Kiểm tra nhanh các payload HTTP 200 có dấu hiệu hết phiên.
  static bool looksLikeSessionExpired(dynamic raw) {
    dynamic data = raw;
    if (data is String) {
      final trimmed = data.trimLeft();
      if (trimmed.isEmpty) return false;
      if (trimmed.startsWith('<')) {
        final lower =
            (trimmed.length > 20000 ? trimmed.substring(0, 20000) : trimmed)
                .toLowerCase();
        if (lower.contains('<!doctype html') || lower.contains('<html')) {
          return lower.contains('login') || lower.contains('đăng nhập');
        }
        return false;
      }
      if (!trimmed.startsWith('{')) return false;
      // Chỉ decode JSON string nếu có từ khóa lỗi để tránh tốn CPU với payload lớn
      final probe =
          (trimmed.length > 4000 ? trimmed.substring(0, 4000) : trimmed)
              .toLowerCase();
      if (!probe.contains('401') &&
          !probe.contains('403') &&
          !probe.contains('expired') &&
          !probe.contains('hết hạn') &&
          !probe.contains('unauthorized') &&
          !probe.contains('invalid_token') &&
          !probe.contains('đăng nhập lại')) {
        return false;
      }
      try {
        data = jsonDecode(trimmed);
      } catch (_) {
        return false;
      }
    }

    if (data is Map) {
      final code = data['code'] ?? data['statusCode'] ?? data['status_code'];
      if (code == 401 || code == 403 || '$code' == '401' || '$code' == '403') {
        return true;
      }
      if (data['result'] != true) {
        final msg = '${data['message'] ?? data['error'] ?? ''}'.toLowerCase();
        if (msg.contains('hết hạn') ||
            msg.contains('expired') ||
            msg.contains('unauthorized') ||
            msg.contains('invalid_token') ||
            msg.contains('đăng nhập lại')) {
          return true;
        }
      }
    }
    return false;
  }

  Future<Response<dynamic>> postJson(
    String path,
    Map<String, dynamic> data,
  ) {
    return dio.post(
      path,
      data: data,
      options: Options(contentType: Headers.jsonContentType),
    );
  }

  Future<Response<dynamic>> postForm(
    String path,
    Map<String, dynamic> data,
  ) {
    return dio.post(
      path,
      data: data,
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );
  }

  Future<void> clearSession() async {
    _lastReloginOkAt = null;
    await storage.delete(StorageKeys.accessToken);
    await storage.delete(StorageKeys.isDemoMode);
    if (!kIsWeb) {
      await cookieJar.deleteAll();
    }
  }
}
