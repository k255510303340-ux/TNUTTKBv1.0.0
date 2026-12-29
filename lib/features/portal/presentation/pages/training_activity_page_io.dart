// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/webview/training_activity_session_cache.dart';
import 'package:tnut_student_app/features/portal/webview/training_activity_sso_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class TrainingActivityPage extends ConsumerStatefulWidget {
  final String title;
  final String portalBaseUrl;
  final String studentId;
  final Color accentColor;
  final String generateTicketPath;
  final String ssoEntryUrl;
  final String redirectParam;

  const TrainingActivityPage({
    super.key,
    this.title = 'Hoạt động rèn luyện sinh viên',
    required this.portalBaseUrl,
    required this.studentId,
    this.accentColor = const Color(0xFF2563EB),
    this.generateTicketPath =
        TrainingActivitySsoService.defaultGenerateTicketPath,
    this.ssoEntryUrl = TrainingActivitySsoService.defaultSsoEntryUrl,
    this.redirectParam = TrainingActivitySsoService.defaultRedirectParam,
  });

  @override
  ConsumerState<TrainingActivityPage> createState() =>
      _TrainingActivityPageState();
}

class _TrainingActivityPageState extends ConsumerState<TrainingActivityPage> {
  final ValueNotifier<int> _progressNotifier = ValueNotifier<int>(0);
  late final WebViewController _controller;

  String _portalHost = '';
  String _ssoHost = '';
  String _baseDomain = '';

  String _currentUrl = '';
  bool _canGoBack = false;
  bool _isResolvingSso = false;
  bool _hasLoadedPage = false;
  bool _usedCachedUrl = false;
  bool _didRetryFreshSso = false;
  bool _isDisposed = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _portalHost = Uri.tryParse(widget.portalBaseUrl)?.host.toLowerCase() ?? '';
    _ssoHost = Uri.tryParse(widget.ssoEntryUrl)?.host.toLowerCase() ?? '';
    final dotIdx = _portalHost.indexOf('.');
    _baseDomain = (dotIdx >= 0 && _portalHost.split('.').length >= 3)
        ? _portalHost.substring(dotIdx + 1)
        : '';

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int p) {
            if (_isDisposed || !mounted) return;
            _progressNotifier.value = p;
            if (p >= 60 && !_hasLoadedPage && !_isResolvingSso) {
              setState(() => _hasLoadedPage = true);
            }
          },
          onUrlChange: (UrlChange change) {
            final url = change.url;
            if (_isDisposed || !mounted || url == null || url.isEmpty) return;
            if (_shouldAutoRenewForUrl(url)) {
              _retryFreshSso();
              return;
            }
            setState(() => _currentUrl = url);
            _maybeCacheLandingUrl(url);
          },
          onPageStarted: (String url) {
            if (_isDisposed || !mounted) return;
            if (_shouldAutoRenewForUrl(url)) {
              _retryFreshSso();
              return;
            }
            setState(() {
              _currentUrl = url;
              _errorText = null;
            });
          },
          onPageFinished: (String url) async {
            if (_isDisposed || !mounted) return;
            if (_shouldAutoRenewForUrl(url)) {
              _retryFreshSso();
              return;
            }
            _progressNotifier.value = 100;
            final back = await _controller.canGoBack();
            if (_isDisposed || !mounted) return;
            setState(() {
              _currentUrl = url;
              _canGoBack = back;
              _hasLoadedPage = true;
            });
            _maybeCacheLandingUrl(url);
          },
          onNavigationRequest: (NavigationRequest request) async {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.navigate;
            final scheme = uri.scheme.toLowerCase();
            if (scheme == 'http' ||
                scheme == 'https' ||
                scheme == 'about' ||
                scheme == 'data' ||
                scheme == 'blob') {
              if (request.isMainFrame && _shouldAutoRenewForUrl(request.url)) {
                _retryFreshSso();
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            }
            try {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            } catch (_) {}
            return NavigationDecision.prevent;
          },
          onWebResourceError: (WebResourceError err) {
            if (_isDisposed || !mounted || err.isForMainFrame == false) return;
            // Bo qua loi huy request khi server dang redirect SSO
            if (err.errorCode == -999 ||
                err.description.toUpperCase().contains('ERR_ABORTED')) {
              return;
            }
            if (_usedCachedUrl && !_didRetryFreshSso) {
              _retryFreshSso();
              return;
            }
            setState(() {
              _isResolvingSso = false;
              _errorText = err.description;
            });
          },
        ),
      );

    _startInitialLoad();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _progressNotifier.dispose();
    super.dispose();
  }

  void _startInitialLoad() {
    final userSwitched = TrainingActivitySessionCache.hasDifferentUser(
      studentId: widget.studentId,
      portalBaseUrl: widget.portalBaseUrl,
    );
    if (userSwitched) {
      TrainingActivitySessionCache.clear();
      _fetchAndLoadFreshSso(clearCookies: true);
      return;
    }

    final cachedUrl = TrainingActivitySessionCache.getValidLandingUrl(
      studentId: widget.studentId,
      portalBaseUrl: widget.portalBaseUrl,
    );
    final cachedUri = cachedUrl == null ? null : Uri.tryParse(cachedUrl);
    if (cachedUri != null && cachedUri.hasScheme) {
      _usedCachedUrl = true;
      _currentUrl = cachedUri.toString();
      _controller.loadRequest(cachedUri);
      return;
    }

    _fetchAndLoadFreshSso(clearCookies: false);
  }

  void _retryFreshSso() {
    if (_isResolvingSso || _didRetryFreshSso) return;
    _usedCachedUrl = false;
    _didRetryFreshSso = true;
    TrainingActivitySessionCache.clear();
    _fetchAndLoadFreshSso(clearCookies: false);
  }

  Future<void> _fetchAndLoadFreshSso({required bool clearCookies}) async {
    if (_isDisposed || !mounted) return;
    setState(() {
      _isResolvingSso = true;
      _errorText = null;
    });
    _progressNotifier.value = 15;

    try {
      final dio = ref.read(tnutApiClientProvider).dio;
      final service = TrainingActivitySsoService(dio);

      final targetFuture = service.fetchTrainingActivityTarget(
        portalBaseUrl: widget.portalBaseUrl,
        generateTicketPath: widget.generateTicketPath,
        ssoEntryUrl: widget.ssoEntryUrl,
        redirectParam: widget.redirectParam,
      );

      final TrainingSsoLaunchTarget target;
      if (clearCookies) {
        final results = await Future.wait<dynamic>([
          targetFuture,
          WebViewCookieManager().clearCookies().catchError((_) => false),
        ]);
        target = results[0] as TrainingSsoLaunchTarget;
      } else {
        target = await targetFuture;
      }

      if (_isDisposed || !mounted) return;

      if (target.isHtml && target.html != null) {
        await _controller.loadHtmlString(
          target.html!,
          baseUrl: target.baseUrl,
        );
      } else {
        final uri = Uri.tryParse(target.url ?? target.baseUrl);
        if (uri == null || !uri.hasScheme) {
          throw Exception('Đường dẫn SSO không hợp lệ.');
        }
        setState(() => _currentUrl = uri.toString());
        await _controller.loadRequest(uri);
      }

      if (_isDisposed || !mounted) return;
      setState(() => _isResolvingSso = false);
    } catch (e) {
      if (_isDisposed || !mounted) return;
      setState(() {
        _isResolvingSso = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  bool _isAllowedTrainingHost(String host) {
    final lower = host.toLowerCase();
    if (lower.isEmpty || lower == _portalHost) return false;
    if (lower == _ssoHost) return true;
    return _baseDomain.isNotEmpty && lower.endsWith('.$_baseDomain');
  }

  bool _looksLikeAuthFailure(Uri uri) {
    final host = uri.host.toLowerCase();
    if (_portalHost.isNotEmpty && host == _portalHost) return true;
    final path = uri.path.toLowerCase();
    final frag = uri.fragment.toLowerCase();
    if (path.contains('/login') ||
        path.contains('dang-nhap') ||
        path.contains('/signin') ||
        path.contains('auth/error') ||
        path.contains('unauthorized') ||
        path.contains('access-denied') ||
        frag.contains('/login') ||
        frag.contains('dang-nhap')) {
      return true;
    }
    if ((path.endsWith('/sso') || path.endsWith('/auth/sso')) &&
        !uri.queryParameters.containsKey('ticket')) {
      return true;
    }
    return false;
  }

  bool _shouldAutoRenewForUrl(String rawUrl) {
    if (!_usedCachedUrl || _didRetryFreshSso || _isResolvingSso) return false;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return false;
    }
    return _looksLikeAuthFailure(uri);
  }

  void _maybeCacheLandingUrl(String rawUrl) {
    if (_isResolvingSso || widget.studentId.trim().isEmpty) return;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) return;
    if (!_isAllowedTrainingHost(uri.host)) return;
    if (uri.queryParameters.containsKey('ticket')) return;
    if (_looksLikeAuthFailure(uri)) return;
    final path = uri.path.toLowerCase();
    if (path.endsWith('/auth/sso') || path.endsWith('/sso')) return;

    TrainingActivitySessionCache.save(
      studentId: widget.studentId,
      portalBaseUrl: widget.portalBaseUrl,
      landingUrl: uri.toString(),
    );
  }

  Future<void> _openExternal() async {
    final fallback = _currentUrl.isNotEmpty ? _currentUrl : widget.ssoEntryUrl;
    final uri = Uri.tryParse(fallback);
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final host = Uri.tryParse(_currentUrl)?.host;
    final subtitle = _isResolvingSso
        ? 'Đang khởi tạo phiên SSO...'
        : ((host != null && host.isNotEmpty)
            ? host
            : (_ssoHost.isNotEmpty ? _ssoHost : 'Điểm rèn luyện'));

    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && _canGoBack) {
          _controller.goBack();
        }
      },
      child: Scaffold(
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
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _isResolvingSso
                                        ? widget.accentColor
                                        : scheme.onSurfaceVariant,
                                    fontWeight: _isResolvingSso
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_canGoBack)
                            IconButton(
                              tooltip: 'Trang trước',
                              icon: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 18,
                              ),
                              onPressed: () => _controller.goBack(),
                            ),
                          IconButton(
                            tooltip: 'Làm mới phiên SSO',
                            icon: _isResolvingSso
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            onPressed: _isResolvingSso
                                ? null
                                : () {
                                    _usedCachedUrl = false;
                                    _didRetryFreshSso = true;
                                    TrainingActivitySessionCache.clear();
                                    _fetchAndLoadFreshSso(clearCookies: false);
                                  },
                          ),
                          IconButton(
                            tooltip: 'Tải lại',
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: _isResolvingSso
                                ? null
                                : () => _controller.reload(),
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
                  builder: (_, int progress, __) {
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
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          _didRetryFreshSso = false;
                                          _fetchAndLoadFreshSso(
                                            clearCookies: false,
                                          );
                                        },
                                        icon: const Icon(Icons.refresh_rounded),
                                        label: const Text('Thử lại'),
                                      ),
                                      LiquidGlassButton(
                                        label: 'Mở trình duyệt',
                                        icon: Icons.open_in_new_rounded,
                                        color: widget.accentColor,
                                        onPressed: _openExternal,
                                      ),
                                    ],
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
                              // Luon mount WebView tu frame dau de khoi dong Chromium song song voi API SSO
                              WebViewWidget(controller: _controller),
                              if (!_hasLoadedPage)
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: scheme.surface.withValues(alpha: 0.9),
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 28,
                                            height: 28,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.6,
                                              color: widget.accentColor,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            _isResolvingSso
                                                ? 'Đang tạo phiên điểm rèn luyện...'
                                                : (_usedCachedUrl
                                                    ? 'Đang mở nhanh phiên đã lưu...'
                                                    : 'Đang tải trang rèn luyện...'),
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}