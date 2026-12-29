import 'dart:convert';

import 'package:dio/dio.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/portal_webview_page.dart';

enum TrainingSsoPayloadType { url, html }

class TrainingSsoLaunchTarget {
  const TrainingSsoLaunchTarget.url({
    required this.url,
    required this.baseUrl,
    this.expiresInSeconds,
  })  : type = TrainingSsoPayloadType.url,
        html = null;

  const TrainingSsoLaunchTarget.html({
    required this.html,
    required this.baseUrl,
    this.expiresInSeconds,
  })  : type = TrainingSsoPayloadType.html,
        url = null;

  final TrainingSsoPayloadType type;
  final String? url;
  final String? html;
  final String baseUrl;
  final int? expiresInSeconds;

  bool get isUrl =>
      type == TrainingSsoPayloadType.url && (url?.isNotEmpty ?? false);
  bool get isHtml =>
      type == TrainingSsoPayloadType.html && (html?.isNotEmpty ?? false);
}

class TrainingActivitySsoService {
  const TrainingActivitySsoService(this.dio);

  static const String defaultGenerateTicketPath = '/api/sso/w-generate-ticket';
  static const String defaultSsoEntryUrl =
      'https://ngoaikhoa.tnut.edu.vn/sae/auth/sso';
  static const String defaultRedirectParam = '';

  final Dio dio;

  /// Gọi thẳng `POST /api/sso/w-generate-ticket` với body `{}` rồi ghép ticket vào `ngoaikhoa.tnut.edu.vn/sae/auth/sso`.
  Future<TrainingSsoLaunchTarget> fetchTrainingActivityTarget({
    required String portalBaseUrl,
    String generateTicketPath = defaultGenerateTicketPath,
    String ssoEntryUrl = defaultSsoEntryUrl,
    String redirectParam = defaultRedirectParam,
  }) {
    final cleanBase = portalBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanPath = generateTicketPath.startsWith('/')
        ? generateTicketPath
        : '/$generateTicketPath';
    final endpointUrl = '$cleanBase$cleanPath';

    return resolveSsoTarget(
      endpointUrl: endpointUrl,
      method: 'POST',
      data: const <String, dynamic>{},
      ssoEntryUrl: ssoEntryUrl,
      redirectParam: redirectParam,
    );
  }

  /// Tiện ích 1 chạm: hiện loading -> gọi API xin ticket mới nhất -> mở thẳng WebView `ngoaikhoa.tnut.edu.vn`.
  static Future<void> openTrainingActivityPortal({
    required BuildContext context,
    required Dio dio,
    required String portalBaseUrl,
    required Color accentColor,
    String title = 'Hoạt động rèn luyện sinh viên',
    String generateTicketPath = defaultGenerateTicketPath,
    String ssoEntryUrl = defaultSsoEntryUrl,
    String redirectParam = defaultRedirectParam,
  }) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    var dialogVisible = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Text(
                    'Đang tạo phiên đăng nhập...',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() => dialogVisible = false);

    try {
      final service = TrainingActivitySsoService(dio);
      final target = await service.fetchTrainingActivityTarget(
        portalBaseUrl: portalBaseUrl,
        generateTicketPath: generateTicketPath,
        ssoEntryUrl: ssoEntryUrl,
        redirectParam: redirectParam,
      );

      if (dialogVisible && context.mounted) {
        navigator.pop();
        dialogVisible = false;
      }
      if (!context.mounted) return;

      final targetHost =
          Uri.tryParse(target.baseUrl)?.host ?? 'ngoaikhoa.tnut.edu.vn';

      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => PortalWebViewPage(
            title: title,
            initialUrl: target.url ?? target.baseUrl,
            initialHtml: target.html,
            baseUrlForHtml: target.baseUrl,
            accentColor: accentColor,
            // Vé ?ticket=... đã tự xác thực trên trang ngoại khóa/DRL, không cần auto-fill form
            autoLogin: false,
            interceptNewWindow: true,
            showLoadingOverlay: false,
            allowedHosts: [targetHost, '*.tnut.edu.vn'],
          ),
        ),
      );
    } catch (e) {
      if (dialogVisible && context.mounted) {
        navigator.pop();
        dialogVisible = false;
      }
      if (!context.mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Không mở được Hoạt động rèn luyện: $e'),
        ),
      );
    }
  }

  /// Không cache URL/ticket SSO để mỗi lần bấm luôn nhận vé mới nhất.
  Future<TrainingSsoLaunchTarget> resolveSsoTarget({
    required String endpointUrl,
    String method = 'POST',
    Map<String, dynamic>? queryParameters,
    dynamic data,
    Map<String, dynamic>? headers,
    String ssoEntryUrl = defaultSsoEntryUrl,
    String redirectParam = defaultRedirectParam,
  }) async {
    final trimmedEndpoint = endpointUrl.trim();
    final reqUri = Uri.tryParse(trimmedEndpoint);
    if (reqUri == null || !reqUri.hasScheme) {
      throw const TnutException('Chưa cấu hình endpoint SSO điểm rèn luyện.');
    }

    Response<String> response;
    try {
      response = await dio.request<String>(
        trimmedEndpoint,
        queryParameters: queryParameters,
        data: data ??
            (method.toUpperCase() == 'POST' ? const <String, dynamic>{} : null),
        options: Options(
          method: method.toUpperCase(),
          headers: headers,
          contentType: Headers.jsonContentType,
          followRedirects: false,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 400,
          responseType: ResponseType.plain,
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }

    // 1. Ưu tiên header Location nếu server trả redirect 3xx
    final location = response.headers.value('location')?.trim() ?? '';
    if (location.isNotEmpty) {
      final resolved = reqUri.resolve(location);
      if (!resolved.isScheme('http') && !resolved.isScheme('https')) {
        throw const TnutException('Liên kết SSO trả về không hợp lệ.');
      }
      if (_isLoginRedirect(resolved, reqUri)) {
        throw const TnutException(
          'Phiên đăng nhập cổng trường đã hết hạn. Vui lòng đăng nhập lại.',
          statusCode: 401,
        );
      }
      return TrainingSsoLaunchTarget.url(
        url: resolved.toString(),
        baseUrl: resolved.origin,
      );
    }

    final raw = (response.data ?? '').trim();
    if (raw.isEmpty) {
      throw const TnutException('Cổng trường không trả về mã SSO.');
    }

    // 2. Phản hồi JSON: hỗ trợ cả trả thẳng URL lẫn trả mã ticket thuần trong `data`
    if (raw.startsWith('{') || raw.startsWith('[') || raw.startsWith('"')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['result'] == false) {
          final msg = (decoded['message'] ?? '').toString().trim();
          throw TnutException(
            msg.isNotEmpty ? msg : 'Không lấy được phiên điểm rèn luyện.',
          );
        }
        final expiresIn = _extractExpiresIn(decoded);

        final foundUrl = _extractUrlFromJson(decoded, depth: 0);
        if (foundUrl != null && foundUrl.isNotEmpty) {
          final resolved = reqUri.resolve(foundUrl);
          if (_isLoginRedirect(resolved, reqUri)) {
            throw const TnutException(
              'Phiên đăng nhập cổng trường đã hết hạn. Vui lòng đăng nhập lại.',
              statusCode: 401,
            );
          }
          return TrainingSsoLaunchTarget.url(
            url: resolved.toString(),
            baseUrl: resolved.origin,
            expiresInSeconds: expiresIn,
          );
        }

        final ticket = _extractTicketFromJson(decoded);
        if (ticket != null && ticket.isNotEmpty) {
          final built = _buildTicketUri(
            ssoEntryUrl: ssoEntryUrl,
            ticket: ticket,
            redirectParam: redirectParam,
          );
          return TrainingSsoLaunchTarget.url(
            url: built.toString(),
            baseUrl: built.origin,
            expiresInSeconds: expiresIn,
          );
        }

        final foundHtml = _extractHtmlFromJson(decoded, depth: 0);
        if (foundHtml != null && foundHtml.isNotEmpty) {
          return TrainingSsoLaunchTarget.html(
            html: foundHtml,
            baseUrl: reqUri.origin,
            expiresInSeconds: expiresIn,
          );
        }
      } on TnutException {
        rethrow;
      } catch (_) {}
    }

    // 3. Chuỗi URL thuần
    final lower = raw.toLowerCase();
    if ((lower.startsWith('http://') || lower.startsWith('https://')) &&
        !raw.contains('\n') &&
        !raw.contains('\r')) {
      final resolved = Uri.tryParse(raw);
      if (resolved != null && !_isLoginRedirect(resolved, reqUri)) {
        return TrainingSsoLaunchTarget.url(
          url: resolved.toString(),
          baseUrl: resolved.origin,
        );
      }
    }

    // 4. HTML form POST tự submit
    if (lower.contains('<form') ||
        lower.startsWith('<!doctype html') ||
        lower.startsWith('<html')) {
      return TrainingSsoLaunchTarget.html(
        html: raw,
        baseUrl: reqUri.origin,
      );
    }

    throw const TnutException(
      'Chưa nhận diện được định dạng phản hồi SSO từ cổng trường.',
    );
  }

  static Uri _buildTicketUri({
    required String ssoEntryUrl,
    required String ticket,
    required String redirectParam,
  }) {
    final entry = Uri.tryParse(ssoEntryUrl.trim());
    if (entry == null || !entry.hasScheme) {
      throw const TnutException('Đường dẫn đích SSO không hợp lệ.');
    }
    final params = <String, String>{
      ...entry.queryParameters,
      'ticket': ticket,
      if (redirectParam.trim().isNotEmpty) 'redirect': redirectParam.trim(),
    };
    return entry.replace(queryParameters: params);
  }

  static String? _extractTicketFromJson(dynamic decoded) {
    if (decoded is String) {
      final t = decoded.trim();
      return _looksLikeTicket(t) ? t : null;
    }
    if (decoded is Map) {
      final data = decoded['data'];
      if (data is String && _looksLikeTicket(data.trim())) {
        return data.trim();
      }
      if (data is Map) {
        for (final k in const ['ticket', 'sso_ticket', 'token', 'code']) {
          final v = data[k];
          if (v is String && _looksLikeTicket(v.trim())) return v.trim();
        }
      }
      for (final k in const ['ticket', 'sso_ticket']) {
        final v = decoded[k];
        if (v is String && _looksLikeTicket(v.trim())) return v.trim();
      }
    }
    return null;
  }

  static bool _looksLikeTicket(String value) {
    if (value.length < 8) return false;
    final lower = value.toLowerCase();
    return !lower.startsWith('http://') &&
        !lower.startsWith('https://') &&
        !lower.startsWith('<') &&
        !value.contains('\n') &&
        !value.contains('\r') &&
        !value.contains(' ');
  }

  static int? _extractExpiresIn(dynamic decoded) {
    if (decoded is! Map) return null;
    final data = decoded['data'];
    final raw =
        (data is Map ? data['expires_in'] : null) ?? decoded['expires_in'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('$raw');
  }

  static bool _isLoginRedirect(Uri target, Uri requestUri) {
    if (target.host.toLowerCase() != requestUri.host.toLowerCase()) {
      return false;
    }
    final path = target.path.toLowerCase();
    final frag = target.fragment.toLowerCase();
    return path.contains('/login') ||
        path.contains('dang-nhap') ||
        frag.contains('/login') ||
        frag.contains('dang-nhap');
  }

  static String? _extractUrlFromJson(dynamic node, {required int depth}) {
    if (depth > 4 || node == null) return null;
    if (node is String) {
      final t = node.trim();
      final lower = t.toLowerCase();
      if ((lower.startsWith('http://') || lower.startsWith('https://')) &&
          !t.contains('\n') &&
          !t.contains('\r')) {
        return t;
      }
      return null;
    }
    if (node is List) {
      for (final item in node) {
        final found = _extractUrlFromJson(item, depth: depth + 1);
        if (found != null) return found;
      }
      return null;
    }
    if (node is Map) {
      const priorityKeys = [
        'sso_url',
        'redirect_url',
        'redirectUrl',
        'url',
        'link',
        'href',
        'data',
        'result_data',
      ];
      for (final key in priorityKeys) {
        if (node.containsKey(key)) {
          final found = _extractUrlFromJson(node[key], depth: depth + 1);
          if (found != null) return found;
        }
      }
      for (final value in node.values) {
        final found = _extractUrlFromJson(value, depth: depth + 1);
        if (found != null) return found;
      }
    }
    return null;
  }

  static String? _extractHtmlFromJson(dynamic node, {required int depth}) {
    if (depth > 4 || node == null) return null;
    if (node is String) {
      final lower = node.trim().toLowerCase();
      if (lower.contains('<form') ||
          lower.startsWith('<!doctype html') ||
          lower.startsWith('<html')) {
        return node;
      }
      return null;
    }
    if (node is Map) {
      const priorityKeys = ['html', 'form', 'content', 'data'];
      for (final key in priorityKeys) {
        if (node.containsKey(key)) {
          final found = _extractHtmlFromJson(node[key], depth: depth + 1);
          if (found != null) return found;
        }
      }
    }
    return null;
  }
}
