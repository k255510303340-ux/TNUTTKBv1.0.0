import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

class OtaUpdateService {
  static const String _owner = 'k255510303340-ux';
  static const String _repo = 'TNUTTKBv1.0.0';

  static Future<void> checkForUpdate(
    BuildContext context, {
    bool showUpToDateDialog = false,
  }) async {
    if (!Platform.isAndroid) return;

    try {
      final info = await PackageInfo.fromPlatform();
      final currentVersion = info.version;
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;

      final uri = Uri.parse(
        'https://api.github.com/repos/$_owner/$_repo/releases/latest',
      );
      final res = await http.get(
        uri,
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'TNUTTKB-Android-App',
        },
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) {
        if (showUpToDateDialog && context.mounted) {
          _showMessageDialog(
            context,
            title: 'Chưa thể kiểm tra cập nhật',
            message: 'Mã phản hồi từ GitHub: ${res.statusCode}.',
          );
        }
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String? ?? '').trim();
      final latestVersion = rawTag.replaceFirst(
        RegExp(r'^v', caseSensitive: false),
        '',
      );
      final assets = (data['assets'] as List? ?? const []);

      Map<String, dynamic>? apkAsset;
      for (final item in assets) {
        if (item is Map<String, dynamic>) {
          final name = (item['name'] as String? ?? '').toLowerCase();
          if (name.endsWith('.apk')) {
            apkAsset = item;
            break;
          }
        }
      }

      final downloadUrl = apkAsset?['browser_download_url'] as String?;
      if (downloadUrl == null ||
          downloadUrl.isEmpty ||
          latestVersion.isEmpty ||
          !_isNewerVersion(latestVersion, currentVersion, currentBuild)) {
        if (showUpToDateDialog && context.mounted) {
          _showMessageDialog(
            context,
            title: 'Đã là bản mới nhất',
            message: 'Bạn đang dùng phiên bản $currentVersion ($currentBuild).',
          );
        }
        return;
      }

      if (!context.mounted) return;
      final body = (data['body'] as String?)?.trim() ?? '';
      _showUpdateDialog(
        context,
        latestVersion: latestVersion,
        notes: body.isNotEmpty
            ? body
            : 'Có phiên bản mới, bấm Cập nhật ngay để tải và cài đặt.',
        downloadUrl: downloadUrl,
      );
    } catch (_) {
      if (showUpToDateDialog && context.mounted) {
        _showMessageDialog(
          context,
          title: 'Lỗi kiểm tra cập nhật',
          message:
              'Không kết nối được tới GitHub. Hãy kiểm tra mạng và thử lại.',
        );
      }
    }
  }

  static bool _isNewerVersion(
    String latest,
    String current,
    int currentBuild,
  ) {
    final latestSplit = latest.split('+');
    final currentSplit = current.split('+');

    final latestParts = _parseVersionParts(latestSplit.first);
    final currentParts = _parseVersionParts(currentSplit.first);

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;

    for (int i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }

    if (latestSplit.length > 1) {
      final latestBuild = int.tryParse(latestSplit[1].trim()) ?? 0;
      return latestBuild > currentBuild;
    }

    return false;
  }

  static List<int> _parseVersionParts(String version) {
    return version
        .split('-')
        .first
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
  }

  static void _showMessageDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  static void _showUpdateDialog(
    BuildContext context, {
    required String latestVersion,
    required String notes,
    required String downloadUrl,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        bool isDownloading = false;
        double? progress;
        String? errorText;

        return StatefulBuilder(
          builder: (ctx, setState) {
            final currentProgress = progress;
            return AlertDialog(
              title: Text('Có bản cập nhật v$latestVersion'),
              content: isDownloading
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(value: currentProgress),
                        const SizedBox(height: 12),
                        Text(
                          currentProgress == null
                              ? 'Đang tải file APK...'
                              : 'Đang tải file APK... ${(currentProgress * 100).toStringAsFixed(0)}%',
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(notes),
                          if (errorText != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              errorText!,
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
              actions: isDownloading
                  ? const []
                  : [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Để sau'),
                      ),
                      FilledButton(
                        onPressed: () async {
                          setState(() {
                            isDownloading = true;
                            progress = 0;
                            errorText = null;
                          });

                          final err = await _downloadAndInstall(
                            downloadUrl,
                            onProgress: (p) {
                              if (ctx.mounted) {
                                setState(() => progress = p);
                              }
                            },
                          );
                          if (!ctx.mounted) return;

                          if (err == null) {
                            Navigator.pop(ctx);
                          } else {
                            setState(() {
                              isDownloading = false;
                              progress = null;
                              errorText = err;
                            });
                          }
                        },
                        child: const Text('Cập nhật ngay'),
                      ),
                    ],
            );
          },
        );
      },
    );
  }

  static Future<String?> _downloadAndInstall(
    String url, {
    required void Function(double? progress) onProgress,
  }) async {
    final client = http.Client();
    IOSink? sink;

    try {
      final request = http.Request('GET', Uri.parse(url));
      request.headers['User-Agent'] = 'TNUTTKB-Android-App';

      final response =
          await client.send(request).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        return 'Tải APK thất bại (HTTP ${response.statusCode}).';
      }

      final totalBytes = response.contentLength ?? 0;
      if (totalBytes <= 0) {
        onProgress(null);
      }

      final dir = await getTemporaryDirectory();
      final apkFile = File('${dir.path}/tnuttkb-update.apk');
      if (await apkFile.exists()) {
        await apkFile.delete();
      }

      sink = apkFile.openWrite();
      int receivedBytes = 0;

      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 60))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (receivedBytes == 0) {
        return 'File APK tải về rỗng.';
      }

      final result = await OpenFilex.open(
        apkFile.path,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type == ResultType.done) return null;

      if (result.type == ResultType.permissionDenied) {
        return 'Hãy cấp quyền "Cài đặt ứng dụng không xác định" rồi thử lại.';
      }
      return 'Không mở được bộ cài APK (${result.message}).';
    } catch (_) {
      return 'Tải hoặc mở file APK thất bại. Hãy kiểm tra mạng và thử lại.';
    } finally {
      await sink?.close();
      client.close();
    }
  }
}
