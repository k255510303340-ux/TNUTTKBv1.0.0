import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_webview_auth_bridge.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PortalWebViewPage extends ConsumerStatefulWidget {
  final String title;
  final String initialUrl;
  final Color accentColor;
  final bool autoLogin;
  final String? targetRoute;
  final bool interceptNewWindow;
  final bool showLoadingOverlay;
  final String? initialHtml;
  final String? baseUrlForHtml;
  final List<String> allowedHosts;
  final Map<String, String> localStorageEntries;
  final Map<String, String> sessionStorageEntries;
  final Map<String, String> Function(String accessToken)? localStorageBuilder;
  final Map<String, String> Function(String accessToken)? sessionStorageBuilder;

  const PortalWebViewPage({
    super.key,
    required this.title,
    required this.initialUrl,
    this.accentColor = const Color(0xFF2563EB),
    this.autoLogin = true,
    this.targetRoute,
    this.interceptNewWindow = true,
    this.showLoadingOverlay = true,
    this.initialHtml,
    this.baseUrlForHtml,
    this.allowedHosts = const [],
    this.localStorageEntries = const {},
    this.sessionStorageEntries = const {},
    this.localStorageBuilder,
    this.sessionStorageBuilder,
  });

  @override
  ConsumerState<PortalWebViewPage> createState() => _PortalWebViewPageState();
}

class _PortalWebViewPageState extends ConsumerState<PortalWebViewPage> {
  final ValueNotifier<int> _progressNotifier = ValueNotifier<int>(0);
  final Set<String> _autoLoginAttemptedHosts = <String>{};

  WebViewController? _controller;
  Uri? _targetUri;
  String _currentUrl = '';
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _isAutoLoggingIn = false;
  bool _isApplyingStorage = false;
  bool _didInjectStorage = false;
  bool _didFinishRouteGuard = false;
  int _restorePollCount = 0;
  int _restoreAttempts = 0;
  int _stableTargetTicks = 0;
  String? _statusBanner;
  String? _errorText;

  Timer? _bannerTimer;
  Timer? _restoreRouteTimer;
  Timer? _overlayTimer;

  String _savedUsername = '';
  String _savedPassword = '';
  bool _isDemo = false;
  Map<String, String> _resolvedLocalStorage = const {};
  Map<String, String> _resolvedSessionStorage = const {};

  bool get _hasInitialHtml =>
      widget.initialHtml != null && widget.initialHtml!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _targetUri = PortalWebViewAuthBridge.resolveTargetUri(
      widget.initialUrl,
      widget.targetRoute,
    );
    _currentUrl = _targetUri?.toString() ?? widget.initialUrl;
    _initWebView();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _restoreRouteTimer?.cancel();
    _overlayTimer?.cancel();
    _progressNotifier.dispose();
    super.dispose();
  }

  Future<void> _initWebView() async {
    final targetUri = _targetUri;
    if (!_hasInitialHtml && (targetUri == null || !targetUri.hasScheme)) {
      if (mounted) {
        setState(() => _errorText = 'URL không hợp lệ: ${widget.initialUrl}');
      }
      return;
    }

    if (!_hasInitialHtml && targetUri != null) {
      await _loadCredentialsAndSyncCookies(targetUri);
    }
    if (!mounted) return;

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'TnutAutoLogin',
        onMessageReceived: _handleAutoLoginChannelMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            _progressNotifier.value = p;
          },
          onPageStarted: (url) {
            if (!mounted) return;
            setState(() {
              _currentUrl = url;
              _errorText = null;
            });
          },
          onPageFinished: (url) async {
            final back = await _controller?.canGoBack() ?? false;
            final forward = await _controller?.canGoForward() ?? false;
            if (!mounted) return;
            _progressNotifier.value = 100;
            setState(() {
              _currentUrl = url;
              _canGoBack = back;
              _canGoForward = forward;
            });

            if (widget.interceptNewWindow) {
              try {
                await _controller?.runJavaScript(
                  PortalWebViewAuthBridge.buildInterceptNewWindowScript(),
                );
              } catch (_) {}
            }

            if (_hasInitialHtml) return;

            try {
              await _controller?.runJavaScript(
                PortalWebViewAuthBridge.installUserInteractionHookScript,
              );
            } catch (_) {}

            final pageUri = Uri.tryParse(url);
            if (pageUri == null) return;

            final didTriggerReload = await _maybeInjectStorage(pageUri);
            if (didTriggerReload || !mounted) return;

            if (_isApplyingStorage) {
              _cancelOverlay();
            }

            if (widget.autoLogin) {
              await _attemptAutoLogin(url);
            }
            if (!mounted) return;

            if (_targetUri != null &&
                PortalWebViewAuthBridge.hasDeepRoute(_targetUri!)) {
              _scheduleRestoreTargetRoute();
            }
          },
          onNavigationRequest: (request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.navigate;
            final scheme = uri.scheme.toLowerCase();
            if (scheme == 'http' ||
                scheme == 'https' ||
                scheme == 'about' ||
                scheme == 'data' ||
                scheme == 'blob') {
              return NavigationDecision.navigate;
            }
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {}
            return NavigationDecision.prevent;
          },
          onWebResourceError: (err) {
            if (err.isForMainFrame == false || !mounted) return;
            _cancelOverlay();
            setState(() => _errorText = err.description);
          },
        ),
      );

    setState(() => _controller = controller);

    if (_hasInitialHtml) {
      await controller.loadHtmlString(
        widget.initialHtml!,
        baseUrl: widget.baseUrlForHtml ?? widget.initialUrl,
      );
      return;
    }

    await controller.loadRequest(targetUri!);
  }

  Future<void> _loadCredentialsAndSyncCookies(Uri targetUri) async {
    final storage = ref.read(secureStorageProvider);
    final authUser = ref.read(authControllerProvider).user;

    _isDemo = (authUser?.isDemo ?? false) ||
        (await storage.read(StorageKeys.isDemoMode)) == 'true';

    final savedUser =
        (await storage.read(StorageKeys.savedUsername))?.trim() ?? '';
    final fallbackId = (await storage.read(StorageKeys.studentId))?.trim() ??
        authUser?.studentId.trim() ??
        '';
    _savedUsername = savedUser.isNotEmpty ? savedUser : fallbackId;
    _savedPassword = await storage.read(StorageKeys.savedPassword) ?? '';

    if (_isDemo) return;

    var token = (await storage.read(StorageKeys.accessToken)) ?? '';
    if (token.isNotEmpty && _isJwtExpired(token)) {
      await ref.read(tnutApiClientProvider).reLoginAndRetry();
      token = (await storage.read(StorageKeys.accessToken)) ?? token;
    }

    final localMap = <String, String>{...widget.localStorageEntries};
    final sessionMap = <String, String>{...widget.sessionStorageEntries};
    if (token.isNotEmpty && widget.localStorageBuilder != null) {
      localMap.addAll(widget.localStorageBuilder!(token));
    }
    if (token.isNotEmpty && widget.sessionStorageBuilder != null) {
      sessionMap.addAll(widget.sessionStorageBuilder!(token));
    }
    _resolvedLocalStorage = localMap;
    _resolvedSessionStorage = sessionMap;

    if (_isTrustedHost(targetUri)) {
      try {
        final cookies = await ref
            .read(tnutApiClientProvider)
            .cookieJar
            .loadForRequest(targetUri);
        final cookieManager = WebViewCookieManager();
        for (final c in cookies) {
          final domain = (c.domain == null || c.domain!.trim().isEmpty)
              ? targetUri.host
              : c.domain!.trim();
          final path =
              (c.path == null || c.path!.trim().isEmpty) ? '/' : c.path!.trim();
          await cookieManager.setCookie(
            WebViewCookie(
              name: c.name,
              value: c.value,
              domain: domain,
              path: path,
            ),
          );
        }
      } catch (_) {
        // Bỏ qua nếu thiết bị/cookie không hỗ trợ đồng bộ trực tiếp
      }
    }
  }

  /// Chỉ bơm token vào đúng host của cổng trường (không phát tán sang subdomain khác).
  Future<bool> _maybeInjectStorage(Uri pageUri) async {
    if (_didInjectStorage || _isDemo || _controller == null) return false;
    if (_resolvedLocalStorage.isEmpty && _resolvedSessionStorage.isEmpty) {
      return false;
    }
    final schoolBase = ref.read(activeSchoolProvider).normalizedBaseUrl;
    if (!PortalWebViewAuthBridge.isExactSchoolHost(pageUri, schoolBase)) {
      return false;
    }

    _didInjectStorage = true;
    _startOverlay(applyingStorage: true);

    try {
      final raw = await _controller!.runJavaScriptReturningResult(
        PortalWebViewAuthBridge.buildStorageInjectionScript(
          localStorageEntries: _resolvedLocalStorage,
          sessionStorageEntries: _resolvedSessionStorage,
        ),
      );
      final status = '$raw'.replaceAll('"', '').trim();
      if (status == 'updated') {
        final target = _targetUri ?? pageUri;
        _didFinishRouteGuard = false;
        _restoreAttempts = 0;
        _stableTargetTicks = 0;

        final sameDoc = pageUri.scheme == target.scheme &&
            pageUri.host.toLowerCase() == target.host.toLowerCase() &&
            pageUri.port == target.port &&
            pageUri.path == target.path &&
            pageUri.query == target.query;
        if (sameDoc) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          if (!mounted || _controller == null) return true;
          await _controller!.runJavaScriptReturningResult('''
            (function() {
              try {
                var target = new URL(${jsonEncode(target.toString())}, window.location.href);
                if (target.origin === window.location.origin && target.href !== window.location.href) {
                  window.history.replaceState(null, '', target.href);
                }
              } catch (_) {}
              return 'ok';
            })();
          ''');
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (!mounted || _controller == null) return true;
          await _controller!.reload();
        } else {
          await _controller!.loadRequest(target);
        }
        return true;
      }
    } catch (_) {}

    if (mounted) {
      _cancelOverlay();
    }
    return false;
  }

  static bool _isJwtExpired(String token) {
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
      return !DateTime.now()
          .toUtc()
          .add(const Duration(seconds: 30))
          .isBefore(expiry);
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic>? _decodeJsJsonMap(Object? raw) {
    if (raw == null) return null;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry('$k', v));
    }
    final text = raw.toString().trim();
    if (text.isEmpty || text == 'null' || text == 'undefined') return null;
    try {
      dynamic decoded = jsonDecode(text);
      if (decoded is String) {
        decoded = jsonDecode(decoded);
      }
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', v));
      }
    } catch (_) {}
    return null;
  }

  bool _isTrustedHost(Uri uri) {
    final schoolBase = ref.read(activeSchoolProvider).normalizedBaseUrl;
    return PortalWebViewAuthBridge.isTrustedSchoolHost(uri, schoolBase) ||
        PortalWebViewAuthBridge.isHostAllowed(uri, widget.allowedHosts);
  }

  void _startOverlay({bool autoLogin = false, bool applyingStorage = false}) {
    _overlayTimer?.cancel();
    if (!mounted) return;
    setState(() {
      if (autoLogin) _isAutoLoggingIn = true;
      if (applyingStorage) _isApplyingStorage = true;
    });
    _overlayTimer = Timer(const Duration(seconds: 5), _cancelOverlay);
  }

  void _cancelOverlay() {
    _overlayTimer?.cancel();
    if (!mounted) return;
    if (_isAutoLoggingIn || _isApplyingStorage) {
      setState(() {
        _isAutoLoggingIn = false;
        _isApplyingStorage = false;
      });
    }
  }

  void _showTempBanner(
    String message, {
    Duration duration = const Duration(seconds: 3),
  }) {
    _bannerTimer?.cancel();
    if (!mounted) return;
    setState(() => _statusBanner = message);
    _bannerTimer = Timer(duration, () {
      if (mounted) {
        setState(() => _statusBanner = null);
      }
    });
  }

  void _handleAutoLoginChannelMessage(JavaScriptMessage message) {
    final msg = message.message;
    if (!mounted) return;
    if (msg == 'filling') {
      _startOverlay(autoLogin: true);
    } else if (msg == 'submitted' || msg.startsWith('submitted:')) {
      _cancelOverlay();
      _showTempBanner('Đã tự động đăng nhập');
      _scheduleRestoreTargetRoute(reset: true);
    } else if (msg == 'captcha') {
      _cancelOverlay();
      _showTempBanner(
        'Đã điền tài khoản — vui lòng nhập mã xác nhận để tiếp tục.',
        duration: const Duration(seconds: 5),
      );
    } else if (msg == 'no_form' || msg == 'done') {
      _cancelOverlay();
    }
  }

  String _routeKey(Uri uri) {
    final frag =
        uri.fragment.trim().replaceAll(RegExp(r'^/+|/+$'), '').toLowerCase();
    if (frag.isNotEmpty) return '#/$frag';
    final path =
        uri.path.trim().replaceAll(RegExp(r'^/+|/+$'), '').toLowerCase();
    return '/$path';
  }

  bool _isHomeLikeRoute(Uri uri) {
    final key = _routeKey(uri);
    return key == '/' || key == '#/home' || key.startsWith('#/home?');
  }

  void _scheduleRestoreTargetRoute({bool reset = false}) {
    final targetUri = _targetUri;
    if (targetUri == null || !PortalWebViewAuthBridge.hasDeepRoute(targetUri)) {
      return;
    }
    if (reset) {
      _didFinishRouteGuard = false;
      _restoreAttempts = 0;
      _stableTargetTicks = 0;
    }
    if (_didFinishRouteGuard) return;
    if (_restoreRouteTimer?.isActive == true && !reset) return;

    _restoreRouteTimer?.cancel();
    _restorePollCount = 0;

    const maxPolls = 16;
    const maxRestoreAttempts = 4;
    const requiredStableTicks = 4;

    void poll() {
      _restoreRouteTimer = Timer(const Duration(milliseconds: 700), () async {
        if (!mounted || _controller == null || _didFinishRouteGuard) {
          return;
        }
        _restorePollCount++;
        try {
          final rawState = await _controller!.runJavaScriptReturningResult(
            PortalWebViewAuthBridge.readLiveStateScript,
          );
          final state = _decodeJsJsonMap(rawState);

          if (state?['interacted'] == true) {
            _didFinishRouteGuard = true;
            return;
          }

          if (state?['hasPassword'] == true) {
            _stableTargetTicks = 0;
            if (_restorePollCount < maxPolls) poll();
            return;
          }

          final liveHref = (state?['href'] as String?)?.trim() ?? '';
          final nowUrl = liveHref.isNotEmpty
              ? liveHref
              : ((await _controller!.currentUrl()) ?? _currentUrl);
          final nowUri = Uri.tryParse(nowUrl);
          if (nowUri == null ||
              nowUri.host.toLowerCase() != targetUri.host.toLowerCase()) {
            if (_restorePollCount < maxPolls) poll();
            return;
          }

          final nowKey = _routeKey(nowUri);
          final targetKey = _routeKey(targetUri);
          if (nowKey == targetKey) {
            _stableTargetTicks++;
            if (_stableTargetTicks >= requiredStableTicks ||
                _restorePollCount >= maxPolls) {
              _didFinishRouteGuard = true;
            } else {
              poll();
            }
            return;
          }

          if (_isHomeLikeRoute(nowUri)) {
            _stableTargetTicks = 0;
            if (_restoreAttempts >= maxRestoreAttempts) {
              _didFinishRouteGuard = true;
              return;
            }
            _restoreAttempts++;
            await _controller!.runJavaScript(
              PortalWebViewAuthBridge.buildSpaRouteScript(
                targetUri.toString(),
              ),
            );
            if (_restorePollCount < maxPolls) {
              poll();
            } else {
              _didFinishRouteGuard = true;
            }
            return;
          }

          _didFinishRouteGuard = true;
        } catch (_) {
          if (_restorePollCount < maxPolls) poll();
        }
      });
    }

    poll();
  }

  Future<void> _attemptAutoLogin(
    String url, {
    bool manual = false,
  }) async {
    if (_controller == null || _isDemo || _hasInitialHtml) return;

    final uri = Uri.tryParse(url);
    if (uri == null || !_isTrustedHost(uri)) {
      if (manual && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chỉ hỗ trợ tự đăng nhập trên trang của trường.'),
          ),
        );
      }
      return;
    }

    if (_savedUsername.isEmpty || _savedPassword.isEmpty) {
      if (manual && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa có mật khẩu đã lưu. Hãy bật "Ghi nhớ đăng nhập" khi đăng nhập app.',
            ),
          ),
        );
      }
      return;
    }

    final hostKey = uri.host.toLowerCase();
    if (!manual && _autoLoginAttemptedHosts.contains(hostKey)) {
      return;
    }
    _autoLoginAttemptedHosts.add(hostKey);

    if (manual) {
      _startOverlay(autoLogin: true);
    }

    try {
      await _controller!.runJavaScript(
        PortalWebViewAuthBridge.buildAutoLoginScript(
          username: _savedUsername,
          password: _savedPassword,
        ),
      );
    } catch (_) {
      _cancelOverlay();
    }
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(_currentUrl);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được trình duyệt ngoài.')),
      );
    }
  }

  Future<void> _goToTargetHome() async {
    final home = _targetUri ?? Uri.tryParse(widget.initialUrl);
    if (home == null) return;
    if (_hasInitialHtml) {
      await _controller?.loadHtmlString(
        widget.initialHtml!,
        baseUrl: widget.baseUrlForHtml ?? widget.initialUrl,
      );
      return;
    }
    try {
      await _controller?.runJavaScript('window.__tnutUserInteracted = false;');
      await _controller?.runJavaScript(
        PortalWebViewAuthBridge.buildSpaRouteScript(home.toString()),
      );
    } catch (_) {
      await _controller?.loadRequest(home);
    }
    _scheduleRestoreTargetRoute(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final host = Uri.tryParse(_currentUrl)?.host ?? _currentUrl;
    final busy = _isAutoLoggingIn || _isApplyingStorage;

    return Scaffold(
      body: LiquidGlassBackground(
        accentColor: widget.accentColor,
        child: SafeArea(
          child: Column(
            children: [
              RepaintBoundary(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: LiquidGlassCard(
                    borderRadius: 999,
                    blur: 12,
                    enableBlur: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Đóng',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                busy
                                    ? (_isApplyingStorage
                                        ? 'Đang đồng bộ phiên đăng nhập...'
                                        : 'Đang tự động đăng nhập...')
                                    : (_hasInitialHtml && host.isEmpty
                                        ? 'Chuyển hướng SSO'
                                        : host),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: busy
                                      ? widget.accentColor
                                      : scheme.onSurfaceVariant,
                                  fontWeight: busy
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_hasInitialHtml)
                          IconButton(
                            tooltip: 'Tự đăng nhập lại',
                            icon: busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            onPressed: busy
                                ? null
                                : () => _attemptAutoLogin(
                                      _currentUrl,
                                      manual: true,
                                    ),
                          ),
                        IconButton(
                          tooltip: 'Tải lại',
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () => _controller?.reload(),
                        ),
                        IconButton(
                          tooltip: 'Mở trình duyệt ngoài',
                          icon: const Icon(Icons.open_in_browser_rounded),
                          onPressed: _openExternal,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<int>(
                valueListenable: _progressNotifier,
                builder: (_, progress, __) {
                  if (progress <= 0 || progress >= 100) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress / 100,
                        minHeight: 3,
                      ),
                    ),
                  );
                },
              ),
              if (_statusBanner != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: widget.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: widget.accentColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                          color: widget.accentColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusBanner!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: _errorText != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: LiquidGlassCard(
                            borderRadius: 24,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.wifi_off_rounded,
                                  size: 42,
                                  color: scheme.error,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _errorText!,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 14),
                                LiquidGlassButton(
                                  label: 'Mở bằng trình duyệt ngoài',
                                  icon: Icons.open_in_new_rounded,
                                  color: widget.accentColor,
                                  onPressed: _openExternal,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        child: Stack(
                          children: [
                            if (_controller == null)
                              const Center(child: CircularProgressIndicator())
                            else
                              WebViewWidget(controller: _controller!),
                            if (widget.showLoadingOverlay && busy)
                              Positioned.fill(
                                child: ColoredBox(
                                  color: scheme.surface.withValues(alpha: 0.82),
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.6,
                                              color: widget.accentColor,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            _isApplyingStorage
                                                ? 'Đang đồng bộ phiên đăng nhập...'
                                                : 'Đang tự động đăng nhập...',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          TextButton(
                                            onPressed: _cancelOverlay,
                                            child: const Text('Bỏ qua'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              RepaintBoundary(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
                  child: LiquidGlassCard(
                    borderRadius: 999,
                    blur: 12,
                    enableBlur: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          tooltip: 'Trang trước',
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                          ),
                          onPressed:
                              _canGoBack ? () => _controller?.goBack() : null,
                        ),
                        IconButton(
                          tooltip: 'Trang sau',
                          icon: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 18,
                          ),
                          onPressed: _canGoForward
                              ? () => _controller?.goForward()
                              : null,
                        ),
                        IconButton(
                          tooltip: 'Trang chủ mục này',
                          icon: const Icon(Icons.home_outlined, size: 22),
                          onPressed: _goToTargetHome,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
