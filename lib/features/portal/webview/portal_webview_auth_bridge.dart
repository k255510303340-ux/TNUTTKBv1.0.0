import 'dart:convert';

class PortalWebViewAuthBridge {
  PortalWebViewAuthBridge._();

  static const Set<String> _multiPartTlds = {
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

  static String registrableDomain(String host) {
    final clean = host.trim().toLowerCase();
    final parts = clean.split('.').where((p) => p.isNotEmpty).toList();
    if (parts.length <= 2) return clean;
    final lastTwo = '${parts[parts.length - 2]}.${parts.last}';
    if (_multiPartTlds.contains(lastTwo) && parts.length >= 3) {
      return '${parts[parts.length - 3]}.$lastTwo';
    }
    return lastTwo;
  }

  static bool isExactSchoolHost(Uri uri, String schoolBaseUrl) {
    final targetHost = uri.host.trim().toLowerCase();
    final schoolHost =
        (Uri.tryParse(schoolBaseUrl)?.host ?? '').trim().toLowerCase();
    return targetHost.isNotEmpty &&
        schoolHost.isNotEmpty &&
        targetHost == schoolHost;
  }

  /// Tin cậy cổng trường đang chọn và các subdomain cùng gốc (VD: *.tnut.edu.vn).
  static bool isTrustedSchoolHost(Uri uri, String schoolBaseUrl) {
    final targetHost = uri.host.trim().toLowerCase();
    if (targetHost.isEmpty) return false;

    final schoolHost =
        (Uri.tryParse(schoolBaseUrl)?.host ?? '').trim().toLowerCase();
    if (schoolHost.isEmpty) return false;

    if (targetHost == schoolHost) return true;
    final root = registrableDomain(schoolHost);
    return targetHost == root || targetHost.endsWith('.$root');
  }

  static bool isHostAllowed(Uri uri, List<String> allowedHosts) {
    final targetHost = uri.host.trim().toLowerCase();
    if (targetHost.isEmpty) return false;
    for (final raw in allowedHosts) {
      var rule = raw.trim().toLowerCase();
      if (rule.isEmpty) continue;
      if (rule.startsWith('*.')) {
        final base = rule.substring(2);
        if (targetHost == base || targetHost.endsWith('.$base')) return true;
      } else if (rule.startsWith('.')) {
        final base = rule.substring(1);
        if (targetHost == base || targetHost.endsWith('.$base')) return true;
      } else if (targetHost == rule) {
        return true;
      }
    }
    return false;
  }

  /// Ghép URL đích từ initialUrl và targetRoute (VD: '/#/dangkymonhoc').
  static Uri? resolveTargetUri(String initialUrl, String? targetRoute) {
    final base = Uri.tryParse(initialUrl.trim());
    final route = targetRoute?.trim() ?? '';
    if (route.isEmpty) return base;

    if (route.startsWith('http://') || route.startsWith('https://')) {
      return Uri.tryParse(route);
    }
    if (base == null || !base.hasScheme) return null;

    if (route.startsWith('/#')) {
      return Uri.tryParse('${base.origin}$route');
    }
    if (route.startsWith('#')) {
      return Uri.tryParse('${base.origin}/$route');
    }
    if (route.startsWith('/')) {
      return base.resolve(route);
    }
    return base.resolve('/$route');
  }

  static bool hasDeepRoute(Uri uri) {
    final frag = uri.fragment.trim().toLowerCase();
    final path = uri.path.trim().toLowerCase();
    final hasFrag = frag.isNotEmpty && frag != '/' && !frag.contains('login');
    final hasPath = path.length > 1 && !path.contains('login');
    return hasFrag || hasPath;
  }

  static const String passwordFieldVisibleScript = '''
    (function() {
      var pws = document.querySelectorAll('input[type="password"]');
      for (var i = 0; i < pws.length; i++) {
        var s = window.getComputedStyle(pws[i]);
        if (s && s.display !== 'none' && s.visibility !== 'hidden' && pws[i].offsetParent !== null) {
          return true;
        }
      }
      return false;
    })();
  ''';

  /// Đánh dấu khi người dùng chạm tay thật vào trang để không kéo ngược về targetRoute nữa.
  static const String installUserInteractionHookScript = '''
    (function() {
      if (window.__tnutTouchHooked) return;
      window.__tnutTouchHooked = true;
      window.__tnutUserInteracted = false;
      function mark(e) {
        if (e && e.isTrusted === false) return;
        window.__tnutUserInteracted = true;
      }
      window.addEventListener('touchstart', mark, { capture: true, passive: true });
      window.addEventListener('pointerdown', mark, { capture: true, passive: true });
    })();
  ''';

  /// Đọc URL thật từ JS + trạng thái ô mật khẩu + trạng thái tương tác người dùng.
  static const String readLiveStateScript = '''
    (function() {
      var hasPassword = false;
      var pws = document.querySelectorAll('input[type="password"]');
      for (var i = 0; i < pws.length; i++) {
        var s = window.getComputedStyle(pws[i]);
        if (s && s.display !== 'none' && s.visibility !== 'hidden' && pws[i].offsetParent !== null) {
          hasPassword = true;
          break;
        }
      }
      return JSON.stringify({
        href: window.location.href || '',
        hasPassword: hasPassword,
        interacted: !!window.__tnutUserInteracted
      });
    })();
  ''';

  /// Bơm localStorage/sessionStorage. Bỏ qua ghi đè CURRENT_USER nếu cùng access_token & userName.
  static String buildStorageInjectionScript({
    Map<String, String> localStorageEntries = const {},
    Map<String, String> sessionStorageEntries = const {},
  }) {
    final lsJson = jsonEncode(localStorageEntries);
    final ssJson = jsonEncode(sessionStorageEntries);
    return '''
      (function() {
        var updated = false;
        function applyEntries(store, entries) {
          Object.keys(entries).forEach(function(k) {
            var v = String(entries[k]);
            var existing = store.getItem(k);
            if (existing === v) return;
            if (k === 'CURRENT_USER' && existing) {
              try {
                var oldObj = JSON.parse(existing);
                var newObj = JSON.parse(v);
                if (oldObj && newObj &&
                    oldObj.access_token &&
                    oldObj.access_token === newObj.access_token &&
                    oldObj.userName === newObj.userName) {
                  return;
                }
              } catch (_) {}
            }
            store.setItem(k, v);
            updated = true;
          });
        }
        try {
          applyEntries(window.localStorage, $lsJson);
        } catch (_) {}
        try {
          applyEntries(window.sessionStorage, $ssJson);
        } catch (_) {}
        return updated ? 'updated' : 'same';
      })();
    ''';
  }

  /// Ép window.open và thẻ <a target="_blank"> mở ngay trong cùng WebView để giữ nguyên phiên.
  static String buildInterceptNewWindowScript() {
    return '''
      (function() {
        if (window.__tnutNewWindowHooked) return;
        window.__tnutNewWindowHooked = true;

        function shouldHandle(rawUrl) {
          if (!rawUrl || typeof rawUrl !== 'string') return false;
          var lower = rawUrl.trim().toLowerCase();
          return lower !== '' &&
            lower !== 'about:blank' &&
            lower.indexOf('javascript:') !== 0 &&
            lower.indexOf('mailto:') !== 0 &&
            lower.indexOf('tel:') !== 0 &&
            lower.indexOf('sms:') !== 0;
        }

        var origOpen = window.open;
        window.open = function(url, target, features) {
          if (shouldHandle(url)) {
            try {
              var resolved = new URL(url, window.location.href).href;
              window.location.href = resolved;
              return window;
            } catch (_) {}
          }
          return typeof origOpen === 'function'
            ? origOpen.apply(window, arguments)
            : null;
        };

        document.addEventListener('click', function(e) {
          var el = e.target;
          while (el && el.tagName !== 'A') {
            el = el.parentElement;
          }
          if (!el) return;
          var t = (el.getAttribute('target') || '').trim().toLowerCase();
          if (!t || t === '_self' || t === '_top' || t === '_parent') return;
          var href = el.getAttribute('href') || '';
          if (!shouldHandle(href)) return;
          try {
            var resolved = new URL(href, window.location.href).href;
            e.preventDefault();
            window.location.href = resolved;
          } catch (_) {}
        }, true);
      })();
    ''';
  }

  /// Chuyển hash route SPA tại chỗ (không reload nguyên trang), hoặc ép URL đích rồi reload sau khi bơm storage.
  static String buildSpaRouteScript(
    String targetUrl, {
    bool reloadAfter = false,
  }) {
    final targetJson = jsonEncode(targetUrl);
    final reloadFlag = reloadAfter ? 'true' : 'false';
    return '''
      (function() {
        var targetHref = $targetJson;
        var reloadAfter = $reloadFlag;
        try {
          var target = new URL(targetHref, window.location.href);
          if (target.origin !== window.location.origin) {
            window.location.replace(target.href);
            return 'replace';
          }
          var samePathAndSearch =
            target.pathname === window.location.pathname &&
            target.search === window.location.search;
          if (samePathAndSearch && !reloadAfter) {
            if (target.hash && target.hash !== window.location.hash) {
              window.location.hash = target.hash;
              return 'hash';
            }
            return 'same';
          }
          if (reloadAfter) {
            if (target.href !== window.location.href) {
              window.history.replaceState(null, '', target.href);
            }
            window.location.reload();
            return 'reload';
          }
          if (target.href !== window.location.href) {
            window.location.replace(target.href);
            return 'replace';
          }
          return 'same';
        } catch (_) {
          return 'error';
        }
      })();
    ''';
  }

  static String buildAutoLoginScript({
    required String username,
    required String password,
  }) {
    final jsUser = jsonEncode(username);
    final jsPass = jsonEncode(password);
    return '''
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

          postStatus('filling');
          setNativeValue(userInput, username);
          setNativeValue(passInput, password);

          if (hasCaptcha(formRoot)) {
            postStatus('captcha');
            return;
          }

          setTimeout(function() {
            var submitBtn = findSubmitButton(formRoot) || findSubmitButton(document);
            if (submitBtn && !submitBtn.disabled) {
              var label = (submitBtn.innerText || submitBtn.textContent || submitBtn.value || '').trim().slice(0, 30);
              submitBtn.click();
              postStatus('submitted:btn:' + label);
              return;
            }
            var form = passInput.closest('form');
            if (form) {
              if (typeof form.requestSubmit === 'function') {
                form.requestSubmit();
                postStatus('submitted:requestSubmit');
              } else {
                form.submit();
                postStatus('submitted:formSubmit');
              }
              return;
            }
            passInput.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true }));
            passInput.dispatchEvent(new KeyboardEvent('keyup', { key: 'Enter', code: 'Enter', keyCode: 13, bubbles: true }));
            postStatus('submitted:enter');
          }, 160);
        }

        tick();
      })();
    ''';
  }
}
