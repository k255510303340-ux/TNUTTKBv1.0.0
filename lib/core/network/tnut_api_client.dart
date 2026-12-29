import 'dart:convert';
import 'dart:math' as math;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';

class _AqTechHeaderSigner {
  /// Kết quả của bảng gốc `.slice(-36).slice(0, 32)` trong main.*.js của cổng AQTech.
  static const List<int> _sc = [
    4,
    165,
    110,
    3,
    44,
    202,
    186,
    28,
    118,
    177,
    32,
    94,
    219,
    6,
    199,
    27,
    101,
    191,
    66,
    115,
    234,
    120,
    10,
    236,
    104,
    108,
    74,
    247,
    68,
    198,
    62,
    203,
  ];

  final math.Random _rng = math.Random();
  int _serverTimeOffsetMs = 0;

  void syncServerTimeFromHeader(String? httpDateHeader) {
    final serverDate = _tryParseHttpDate(httpDateHeader);
    if (serverDate == null) return;
    _serverTimeOffsetMs = DateTime.now().toUtc().millisecondsSinceEpoch -
        serverDate.millisecondsSinceEpoch;
  }

  static String extractApiRoute(String rawUrl) {
    var lower = rawUrl.toLowerCase();
    if (lower.startsWith('api/')) {
      lower = '/$lower';
    }
    if (!lower.contains('/api/')) return '';
    return lower.split('/api/')[1].toUpperCase();
  }

  String generateUa(String apiRoute) {
    final route = apiRoute.length > 22 ? apiRoute.substring(0, 22) : apiRoute;
    final prefix = _rnd(89) + 10;
    final ts = DateTime.now().millisecondsSinceEpoch - _serverTimeOffsetMs;
    final suffix = _rnd(89) + 10;
    final payload = '$prefix$ts$suffix$route';

    final seed = _rnd(31);
    final encoded = _ec(payload, seed);
    final codeUnits = <int>[seed + 32, ...encoded];
    final latinText = String.fromCharCodes(codeUnits);
    return base64Encode(utf8.encode(latinText));
  }

  int _rnd(int max) => _rng.nextInt(max) + 1;

  List<int> _rk(int seed) {
    final step = (seed % 3) + 1;
    return List<int>.generate(
      10,
      (i) => _sc[(seed + i * step) % _sc.length],
      growable: false,
    );
  }

  List<int> _ec(String payload, int seed) {
    final key = _rk(seed).reversed.toList(growable: false);
    final codes = payload.codeUnits;
    return List<int>.generate(
      codes.length,
      (i) => codes[i] ^ key[i % key.length],
      growable: false,
    );
  }

  static DateTime? _tryParseHttpDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final m = RegExp(
      r'^\w+,\s+(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})\s+GMT$',
    ).firstMatch(raw.trim());
    if (m == null) return null;
    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };
    final month = months[m.group(2)!.toLowerCase()];
    if (month == null) return null;
    return DateTime.utc(
      int.parse(m.group(3)!),
      month,
      int.parse(m.group(1)!),
      int.parse(m.group(4)!),
      int.parse(m.group(5)!),
      int.parse(m.group(6)!),
    );
  }
}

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
  static const String refreshTokenStorageKey = 'tnut_refresh_token';
  static const String idpcStorageKey = 'tnut_idpc';

  static const String _retryCountExtraKey = '_relogin_retry_count';
  static const String _sentTokenExtraKey = '_sent_access_token';
  static const int _maxAuthRetries = 2;
  static const Duration _proactiveSkipWindow = Duration(seconds: 15);
  static const String _webProxyBaseUrl = String.fromEnvironment(
    'TNUT_PROXY_URL',
    defaultValue: 'https://tnut-api-proxy.tnuttkb.workers.dev',
  );
  static const String _tnutPortalHost = 'portal.tnut.edu.vn';

  final SecureStorage storage;
  final CookieJar cookieJar;
  final String Function()? _baseUrlProvider;
  final _AqTechHeaderSigner _headerSigner = _AqTechHeaderSigner();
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

          final sameHost = _isSameHost(options, currentBase);
          if (sameHost) {
            final apiRoute = _AqTechHeaderSigner.extractApiRoute(
              options.uri.toString(),
            );
            if (apiRoute.isNotEmpty) {
              options.headers['ua'] = _headerSigner.generateUa(apiRoute);
              if (!options.headers.containsKey('idpc')) {
                final savedIdpc =
                    (await storage.read(idpcStorageKey))?.trim() ?? '';
                options.headers['idpc'] =
                    savedIdpc.isNotEmpty ? savedIdpc : '0';
              }
            }
          }

          // Không đính kèm token cũ đã hết hạn vào request đăng nhập / refresh
          if (_isAuthPath(options)) {
            options.headers.remove('Authorization');
            options.headers.remove('authorization');
            options.extra.remove(_sentTokenExtraKey);
            return handler.next(options);
          }

          if (sameHost) {
            var token = await storage.read(StorageKeys.accessToken);
            final retryCount =
                (options.extra[_retryCountExtraKey] as int?) ?? 0;
            final recentlyRefreshed = _lastReloginOkAt != null &&
                DateTime.now().difference(_lastReloginOkAt!) <
                    _proactiveSkipWindow;

            // Chủ động gia hạn nếu JWT đã/sắp hết hạn (30s) mà KHÔNG tiêu hao lượt retry 401
            if (retryCount == 0 &&
                !recentlyRefreshed &&
                token != null &&
                token.isNotEmpty &&
                _isJwtExpiredOrExpiringSoon(token)) {
              final isDemo =
                  (await storage.read(StorageKeys.isDemoMode)) == 'true';
              if (!isDemo) {
                final ok = await reLoginAndRetry(failedToken: token);
                if (ok) {
                  token = await storage.read(StorageKeys.accessToken);
                }
              }
            }

            if (token != null && token.isNotEmpty) {
              options.headers.remove('authorization');
              options.headers['Authorization'] = 'Bearer $token';
              options.extra[_sentTokenExtraKey] = token;
            }
          }
          return handler.next(options);
        },
        onResponse: (response, handler) async {
          final req = response.requestOptions;
          final currentBase = _normalizeBaseUrl(_baseUrlProvider?.call());
          final sameHost = _isSameHost(req, currentBase);
          if (sameHost) {
            _headerSigner.syncServerTimeFromHeader(
              response.headers.value('date'),
            );
          }

          final retryCount = (req.extra[_retryCountExtraKey] as int?) ?? 0;

          // Bắt cả các phản hồi HTTP 200 nhưng payload báo hết phiên ("expired" / code 401)
          if (!_isAuthPath(req) &&
              sameHost &&
              retryCount < _maxAuthRetries &&
              looksLikeSessionExpired(response.data)) {
            final isDemo =
                (await storage.read(StorageKeys.isDemoMode)) == 'true';
            if (!isDemo) {
              req.extra[_retryCountExtraKey] = retryCount + 1;
              final sentToken = (req.extra[_sentTokenExtraKey] as String?) ??
                  _extractBearerToken(req.headers);
              final ok = await reLoginAndRetry(failedToken: sentToken);
              if (ok) {
                final token = await storage.read(StorageKeys.accessToken);
                if (token != null && token.isNotEmpty) {
                  req.headers.remove('authorization');
                  req.headers['Authorization'] = 'Bearer $token';
                  req.extra[_sentTokenExtraKey] = token;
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
          final sameHost = _isSameHost(req, currentBase);
          if (sameHost && error.response != null) {
            _headerSigner.syncServerTimeFromHeader(
              error.response!.headers.value('date'),
            );
          }

          final retryCount = (req.extra[_retryCountExtraKey] as int?) ?? 0;

          if (!_isAuthPath(req) &&
              sameHost &&
              retryCount < _maxAuthRetries &&
              (status == 401 || status == 403)) {
            final isDemo =
                (await storage.read(StorageKeys.isDemoMode)) == 'true';
            if (!isDemo) {
              req.extra[_retryCountExtraKey] = retryCount + 1;
              final sentToken = (req.extra[_sentTokenExtraKey] as String?) ??
                  _extractBearerToken(req.headers);
              final ok = await reLoginAndRetry(failedToken: sentToken);
              if (ok) {
                final token = await storage.read(StorageKeys.accessToken);
                if (token != null && token.isNotEmpty) {
                  req.headers.remove('authorization');
                  req.headers['Authorization'] = 'Bearer $token';
                  req.extra[_sentTokenExtraKey] = token;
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

  static String? _extractBearerToken(Map<String, dynamic> headers) {
    final raw = headers['Authorization'] ?? headers['authorization'];
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.toLowerCase().startsWith('bearer ')) {
        return trimmed.substring(7).trim();
      }
    }
    return null;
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

  Future<bool> _tryRefreshWithToken() async {
    final isDemo = (await storage.read(StorageKeys.isDemoMode)) == 'true';
    if (isDemo) return false;

    final refreshToken =
        (await storage.read(refreshTokenStorageKey))?.trim() ?? '';
    if (refreshToken.isEmpty) return false;

    try {
      final path = TnutConfig.fullPath(TnutConfig.loginPath);
      final res = await postForm(path, {
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
      });

      dynamic raw = res.data;
      if (raw is String && raw.trim().startsWith('{')) {
        raw = jsonDecode(raw);
      }
      if (raw is! Map) return false;
      final body = Map<String, dynamic>.from(raw);
      final nested = body['data'] is Map
          ? Map<String, dynamic>.from(body['data'] as Map)
          : body;

      String pick(List<String> keys) {
        for (final k in keys) {
          for (final m in [body, nested]) {
            final v = m[k]?.toString().trim() ?? '';
            if (v.isNotEmpty) return v;
          }
        }
        return '';
      }

      final newAccess = pick(const ['access_token', 'token']);
      if (newAccess.isEmpty) return false;

      await storage.write(StorageKeys.accessToken, newAccess);
      final newRefresh = pick(const ['refresh_token', 'refreshToken']);
      if (newRefresh.isNotEmpty) {
        await storage.write(refreshTokenStorageKey, newRefresh);
      }
      final newIdpc = pick(const ['idpc']);
      if (newIdpc.isNotEmpty) {
        await storage.write(idpcStorageKey, newIdpc);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Gia hạn đơn luồng: nếu luồng khác vừa đổi token rồi thì dùng luôn token mới,
  /// không gọi refresh/login trùng gây hủy phiên trên server TNUT.
  Future<bool> reLoginAndRetry({String? failedToken}) {
    final existing = _reloginFuture;
    if (existing != null) return existing;

    final future = () async {
      try {
        final currentToken =
            (await storage.read(StorageKeys.accessToken))?.trim() ?? '';
        final failed = failedToken?.trim() ?? '';
        if (failed.isNotEmpty &&
            currentToken.isNotEmpty &&
            currentToken != failed) {
          if (kDebugMode) {
            debugPrint(
              '[TnutAuth] Token đã được luồng khác gia hạn -> thử lại bằng token mới.',
            );
          }
          return true;
        }

        final refreshed = await _tryRefreshWithToken();
        if (kDebugMode) {
          debugPrint('[TnutAuth] refresh_token -> $refreshed');
        }
        if (refreshed) {
          _lastReloginOkAt = DateTime.now();
          return true;
        }

        final ok =
            await (onSessionExpiredReLogin?.call() ?? Future.value(false));
        if (kDebugMode) {
          debugPrint('[TnutAuth] fallback re-login -> $ok');
        }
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
    await storage.delete(refreshTokenStorageKey);
    await storage.delete(idpcStorageKey);
    if (!kIsWeb) {
      await cookieJar.deleteAll();
    }
  }
}
