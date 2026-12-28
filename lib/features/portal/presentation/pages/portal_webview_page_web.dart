// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class PortalWebViewPage extends StatefulWidget {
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
  State<PortalWebViewPage> createState() => _PortalWebViewPageState();
}

class _PortalWebViewPageState extends State<PortalWebViewPage> {
  String? _errorText;

  Future<void> _openInNewTab() async {
    final uri = Uri.tryParse(widget.initialUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      setState(
          () => _errorText = 'Đường dẫn không hợp lệ: ${widget.initialUrl}');
      return;
    }

    setState(() => _errorText = null);
    final ok = await launchUrl(uri, webOnlyWindowName: '_blank');
    if (!ok && mounted) {
      setState(() {
        _errorText =
            'Trình duyệt chặn mở tab mới. Hãy sao chép link bên dưới để mở thủ công.';
      });
    }
  }

  Future<void> _copyUrl() async {
    await Clipboard.setData(ClipboardData(text: widget.initialUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép đường dẫn.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        foregroundColor: widget.accentColor,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.open_in_new_rounded,
                    size: 48, color: widget.accentColor),
                const SizedBox(height: 16),
                Text(
                  'Trên bản Web/PWA, trang cổng thông tin sẽ mở trong tab mới để tránh bị trình duyệt chặn nhúng.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                SelectableText(
                  widget.initialUrl,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                if (widget.autoLogin) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Nếu trang trường yêu cầu đăng nhập lại, hãy đăng nhập trực tiếp trên tab vừa mở.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorText!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openInNewTab,
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.accentColor,
                    ),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Mở trên tab mới'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _copyUrl,
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Sao chép đường dẫn'),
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
