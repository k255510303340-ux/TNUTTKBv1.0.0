import 'dart:async';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PortalWebViewPage extends ConsumerStatefulWidget {
  final String title;
  final String initialUrl;
  final Color accentColor;
  final bool autoLogin;

  const PortalWebViewPage({
    super.key,
    required this.title,
    required this.initialUrl,
    this.accentColor = const Color(0xFF2563EB),
    this.autoLogin = true,
  });

  @override
  ConsumerState<PortalWebViewPage> createState() => _PortalWebViewPageState();
}

class _PortalWebViewPageState extends ConsumerState<PortalWebViewPage> {
  final ValueNotifier<int> _progressNotifier = ValueNotifier<int>(0);
  final Set<String> _autoLoginAttemptedHosts = <String>{};

  WebViewController? _controller;
  String _currentUrl = '';
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _isAutoLoggingIn = false;
  bool _didRestoreTargetAfterLogin = false;
  String? _statusBanner;
  String? _errorText;

  Timer? _bannerTimer;
  Timer? _restoreRouteTimer;

  String _savedUsername = '';
  String _savedPassword = '';
  bool _isDemo = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    _initWebView();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _restoreRouteTimer?.cancel();
    _progressNotifier.dispose();
    super.dispose();
  }

  Future<void> _initWebView() async {
    final uri = Uri.tryParse(widget.initialUrl);
    if (uri == null || !uri.hasScheme) {
      if (mounted) {
        setState(() => _errorText = 'URL không hợp lệ: ${widget.initialUrl}');
      }
      return;
    }

    await _loadCredentialsAndSyncCookies(uri);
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

            if (widget.autoLogin) {
              await _attemptAutoLogin(url);
            }
          },
          onWebResourceError: (err) {
            if (err.isForMainFrame == false || !mounted) return;
            setState(() => _errorText = err.description);
          },
        ),
      );

    setState(() => _controller = controller);
    await controller.loadRequest(uri);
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

    // Nếu token đã hết hạn, chủ động gia hạn 1 lần để có cookie mới nhất
    final token = await storage.read(StorageKeys.accessToken);
    if (token != null && token.isNotEmpty && _isJwtExpired(token)) {
      await ref.read(tnutApiClientProvider).reLoginAndRetry();
    }

    // Đồng bộ cookie hiện có từ Dio CookieJar sang WebView cho đúng tên miền tin cậy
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

  static String _registrableDomain(String host) {
    final clean = host.trim().toLowerCase();
    final parts = clean.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length <= 2) return clean;
    final lastTwo = '${parts[parts.length - 2]}.${parts.last}';
    const multiPartTlds = {
      'edu.vn',
      'gov.vn',
      'com.vn',
      'org.vn',
      'net.vn',
      'ac.vn',
      'edu.au',
      'co.uk',
      'ac.uk',
    };
    if (multiPartTlds.contains(lastTwo) && parts.length >= 3) {
      return '${parts[parts.length - 3]}.$lastTwo';
    }
    return lastTwo;
  }

  /// Chỉ cho phép tự điền tài khoản ở cổng trường đang chọn hoặc các trang phụ cùng tên miền (VD: *.tnut.edu.vn).
  bool _isTrustedHost(Uri uri) {
    final targetHost = uri.host.trim().toLowerCase();
    if (targetHost.isEmpty) return false;

    final schoolBase = ref.read(activeSchoolProvider).normalizedBaseUrl;
    final schoolHost =
        (Uri.tryParse(schoolBase)?.host ?? '').trim().toLowerCase();
    if (schoolHost.isEmpty) return false;

    if (targetHost == schoolHost) return true;
    final root = _registrableDomain(schoolHost);
    return targetHost == root || targetHost.endsWith('.$root');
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
    if (!mounted) return;
    switch (message.message) {
      case 'submitted':
        setState(() => _isAutoLoggingIn = false);
        _showTempBanner('Đã tự động đăng nhập');
        _scheduleRestoreTargetRoute();
      case 'captcha':
        setState(() => _isAutoLoggingIn = false);
        _showTempBanner(
          'Đã điền tài khoản — vui lòng nhập mã xác nhận để tiếp tục.',
          duration: const Duration(seconds: 5),
        );
      case 'no_form':
      case 'done':
        if (_isAutoLoggingIn) {
          setState(() => _isAutoLoggingIn = false);
        }
    }
  }

  /// Nếu người dùng mở 1 đường dẫn sâu (VD /#/dangkymonhoc) mà cổng web chuyển về trang chủ sau đăng nhập,
  /// tự điều hướng lại đúng trang đích 1 lần.
  void _scheduleRestoreTargetRoute() {
    if (_didRestoreTargetAfterLogin) return;
    final initialUri = Uri.tryParse(widget.initialUrl);
    if (initialUri == null) return;
    final hasDeepTarget = (initialUri.fragment.isNotEmpty &&
            initialUri.fragment != '/' &&
            !initialUri.fragment.toLowerCase().contains('login')) ||
        (initialUri.path.length > 1 &&
            !initialUri.path.toLowerCase().contains('login'));
    if (!hasDeepTarget) return;

    _restoreRouteTimer?.cancel();
    _restoreRouteTimer = Timer(const Duration(milliseconds: 2200), () async {
      if (!mounted || _controller == null || _didRestoreTargetAfterLogin) {
        return;
      }
      try {
        final stillHasPassword =
            await _controller!.runJavaScriptReturningResult(
          '''
          (function() {
            var pws = document.querySelectorAll('input[type="password"]');
            for (var i = 0; i < pws.length; i++) {
              var s = window.getComputedStyle(pws[i]);
              if (s.display !== 'none' && s.visibility !== 'hidden' && pws[i].offsetParent !== null) {
                return true;
              }
            }
            return false;
          })();
          ''',
        );
        if (stillHasPassword == true || '$stillHasPassword' == 'true') return;

        final nowUrl = (await _controller!.currentUrl()) ?? _currentUrl;
        final nowUri = Uri.tryParse(nowUrl);
        if (nowUri != null &&
            nowUri.host.toLowerCase() == initialUri.host.toLowerCase() &&
            nowUrl != widget.initialUrl) {
          _didRestoreTargetAfterLogin = true;
          await _controller!.loadRequest(initialUri);
        }
      } catch (_) {}
    });
  }

  Future<void> _attemptAutoLogin(
    String url, {
    bool manual = false,
  }) async {
    if (_controller == null || _isDemo) return;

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

    if (mounted) {
      setState(() => _isAutoLoggingIn = true);
    }

    final jsUser = jsonEncode(_savedUsername);
    final jsPass = jsonEncode(_savedPassword);

    final script = '''
      (function() {
        var username = $jsUser;
        var password = $jsPass;
        var maxTries = 12;
        var tries = 0;

        if (window.__tnutAutoLoginTimer) {
          clearTimeout(window.__tnutAutoLoginTimer);
          window.__tnutAutoLoginTimer = null;
        }

        function postStatus(msg) {
          try {
            if (window.TnutAutoLogin && typeof window.TnutAutoLogin.postMessage === 'function') {
              window.TnutAutoLogin.postMessage(msg);
            }
          } catch (_) {}
        }

        function isVisible(el) {
          if (!el || el.disabled) return false;
          var style = window.getComputedStyle(el);
          if (!style || style.display === 'none' || style.visibility === 'hidden' || style.opacity === '0') {
            return false;
          }
          var rect = el.getBoundingClientRect();
          return rect.width > 0 && rect.height > 0;
        }

        function setNativeValue(input, value) {
          input.focus();
          var proto = window.HTMLInputElement && window.HTMLInputElement.prototype;
          var desc = proto ? Object.getOwnPropertyDescriptor(proto, 'value') : null;
          if (desc && typeof desc.set === 'function') {
            desc.set.call(input, value);
          } else {
            input.value = value;
          }
          input.dispatchEvent(new Event('input', { bubbles: true }));
          input.dispatchEvent(new Event('change', { bubbles: true }));
          input.dispatchEvent(new Event('blur', { bubbles: true }));
        }

        function hasCaptcha(root) {
          var inputs = root.querySelectorAll('input, img, iframe');
          for (var i = 0; i < inputs.length; i++) {
            var el = inputs[i];
            var meta = (
              (el.name || '') + ' ' +
              (el.id || '') + ' ' +
              (el.placeholder || '') + ' ' +
              (el.className || '') + ' ' +
              (el.src || '')
            ).toLowerCase();
            if (meta.indexOf('captcha') !== -1 ||
                meta.indexOf('recaptcha') !== -1 ||
                meta.indexOf('mã bảo vệ') !== -1 ||
                meta.indexOf('ma bao ve') !== -1) {
              return true;
            }
          }
          return false;
        }

        function findUserInput(root, passInput) {
          var preferred = root.querySelectorAll(
            'input[name*="user" i], input[name*="ma" i], input[name*="sv" i], input[name*="login" i], input[name*="account" i], input[formcontrolname*="user" i], input[type="email"], input[type="text"], input:not([type])'
          );
          var fallback = null;
          for (var i = 0; i < preferred.length; i++) {
            var el = preferred[i];
            if (el === passInput || !isVisible(el)) continue;
            var t = (el.type || 'text').toLowerCase();
            if (t === 'password' || t === 'hidden' || t === 'checkbox' || t === 'radio' || t === 'submit' || t === 'button' || t === 'search') {
              continue;
            }
            var hint = ((el.name || '') + ' ' + (el.id || '') + ' ' + (el.placeholder || '')).toLowerCase();
            if (hint.indexOf('captcha') !== -1 || hint.indexOf('tìm') !== -1 || hint.indexOf('search') !== -1) {
              continue;
            }
            if (hint.indexOf('user') !== -1 || hint.indexOf('tài khoản') !== -1 || hint.indexOf('tai khoan') !== -1 ||
                hint.indexOf('đăng nhập') !== -1 || hint.indexOf('dang nhap') !== -1 || hint.indexOf('mssv') !== -1 ||
                hint.indexOf('mã sv') !== -1 || hint.indexOf('ma sv') !== -1 || hint.indexOf('sinh viên') !== -1 ||
                hint.indexOf('email') !== -1) {
              return el;
            }
            if (!fallback) fallback = el;
          }
          return fallback;
        }

        function findSubmitButton(root) {
          var explicit = root.querySelectorAll('button[type="submit"], input[type="submit"]');
          for (var i = 0; i < explicit.length; i++) {
            if (isVisible(explicit[i])) return explicit[i];
          }
          var candidates = root.querySelectorAll('button, a.btn, [role="button"]');
          for (var j = 0; j < candidates.length; j++) {
            var btn = candidates[j];
            if (!isVisible(btn)) continue;
            var txt = (btn.innerText || btn.textContent || btn.value || '').trim().toLowerCase();
            if (txt.indexOf('đăng nhập') !== -1 || txt.indexOf('dang nhap') !== -1 ||
                txt === 'login' || txt === 'sign in' || txt.indexOf('log in') !== -1) {
              return btn;
            }
          }
          return null;
        }

        function tick() {
          tries++;
          var passInputs = document.querySelectorAll('input[type="password"]');
          var passInput = null;
          for (var i = 0; i < passInputs.length; i++) {
            if (isVisible(passInputs[i])) {
              passInput = passInputs[i];
              break;
            }
          }

          if (!passInput) {
            if (tries < maxTries) {
              window.__tnutAutoLoginTimer = setTimeout(tick, 350);
            } else {
              postStatus('no_form');
            }
            return;
          }

          var formRoot = passInput.closest('form') || document;
          var userInput = findUserInput(formRoot, passInput) || findUserInput(document, passInput);
          if (!userInput) {
            if (tries < maxTries) {
              window.__tnutAutoLoginTimer = setTimeout(tick, 350);
            } else {
              postStatus('no_form');
            }
            return;
          }

          setNativeValue(userInput, username);
          setNativeValue(passInput, password);

          if (hasCaptcha(formRoot)) {
            postStatus('captcha');
            return;
          }

          setTimeout(function() {
            var submitBtn = findSubmitButton(formRoot) || findSubmitButton(document);
            if (submitBtn && !submitBtn.disabled) {
              submitBtn.click();
              postStatus('submitted');
              return;
            }
            var form = passInput.closest('form');
            if (form) {
              if (typeof form.requestSubmit === 'function') {
                form.requestSubmit();
              } else {
                form.submit();
              }
              postStatus('submitted');
              return;
            }
            passInput.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true }));
            passInput.dispatchEvent(new KeyboardEvent('keyup', { key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true }));
            postStatus('submitted');
          }, 180);
        }

        tick();
      })();
    ''';

    try {
      await _controller!.runJavaScript(script);
    } catch (_) {
      if (mounted) {
        setState(() => _isAutoLoggingIn = false);
      }
    }
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(_currentUrl);
    if (uri == null) return;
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
    final host = Uri.tryParse(_currentUrl)?.host ?? _currentUrl;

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
                                _isAutoLoggingIn
                                    ? 'Đang tự động đăng nhập...'
                                    : host,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _isAutoLoggingIn
                                      ? widget.accentColor
                                      : scheme.onSurfaceVariant,
                                  fontWeight: _isAutoLoggingIn
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tự đăng nhập lại',
                          icon: _isAutoLoggingIn
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login_rounded),
                          onPressed: _isAutoLoggingIn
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
                        child: _controller == null
                            ? const Center(child: CircularProgressIndicator())
                            : WebViewWidget(controller: _controller!),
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
                          tooltip: 'Trang chủ cổng trường',
                          icon: const Icon(Icons.home_outlined, size: 22),
                          onPressed: () {
                            final home = Uri.tryParse(widget.initialUrl);
                            if (home != null) _controller?.loadRequest(home);
                          },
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
