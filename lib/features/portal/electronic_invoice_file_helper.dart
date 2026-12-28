import 'dart:io';

import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'electronic_invoice_section.dart';

class ElectronicInvoiceFileHelper {
  ElectronicInvoiceFileHelper._();

  static const MethodChannel _channel =
      MethodChannel('vn.tnut.app/file_downloader');

  static Future<SavedInvoiceResult> savePdfBytes(
    Uint8List bytes,
    String fileName,
  ) async {
    if (bytes.isEmpty) {
      throw Exception('Dữ liệu hóa đơn PDF rỗng.');
    }

    final finalName = _sanitizePdfFileName(fileName);

    if (Platform.isAndroid) {
      try {
        final savedLocation = await _channel.invokeMethod<String>(
          'saveToDownloads',
          <String, dynamic>{
            'fileName': finalName,
            'bytes': bytes,
            'mimeType': 'application/pdf',
          },
        );
        if (savedLocation == null || savedLocation.isEmpty) {
          throw Exception('Không lưu được hóa đơn vào thư mục Tải xuống.');
        }

        // Tạo bản tạm để nút "Mở file" trên SnackBar mở trực tiếp được
        String? openPath;
        try {
          final tempDir = await getTemporaryDirectory();
          if (!await tempDir.exists()) {
            await tempDir.create(recursive: true);
          }
          final tempFile = File('${tempDir.path}/$finalName');
          await tempFile.writeAsBytes(bytes, flush: true);
          openPath = tempFile.path;
        } catch (_) {
          openPath = null;
        }

        return SavedInvoiceResult(
          displayLocation: savedLocation,
          openPath: openPath,
        );
      } on MissingPluginException {
        // Phòng trường hợp chưa cập nhật MainActivity.kt
        final docsDir = await getApplicationDocumentsDirectory();
        if (!await docsDir.exists()) {
          await docsDir.create(recursive: true);
        }
        final fallbackFile = File('${docsDir.path}/$finalName');
        await fallbackFile.writeAsBytes(bytes, flush: true);
        return SavedInvoiceResult(
          displayLocation: fallbackFile.path,
          openPath: fallbackFile.path,
        );
      } on PlatformException catch (e) {
        throw Exception(e.message ?? 'Không lưu được hóa đơn vào Tải xuống.');
      }
    }

    // iOS & nền tảng khác: lưu vào Documents để giữ vĩnh viễn và hiện trong app Tệp
    final docsDir = await getApplicationDocumentsDirectory();
    if (!await docsDir.exists()) {
      await docsDir.create(recursive: true);
    }
    final file = File('${docsDir.path}/$finalName');
    await file.writeAsBytes(bytes, flush: true);

    return SavedInvoiceResult(
      displayLocation: Platform.isIOS
          ? 'Tệp → Trên iPhone của tôi → TNUTTKB/$finalName'
          : file.path,
      openPath: file.path,
    );
  }

  static Future<void> openLocalPdf(String path) async {
    final cleanPath = path.trim();
    if (cleanPath.isEmpty || !await File(cleanPath).exists()) {
      throw Exception('Không tìm thấy file hóa đơn PDF trên thiết bị.');
    }

    final result = await OpenFilex.open(
      cleanPath,
      type: 'application/pdf',
      uti: Platform.isIOS ? 'com.adobe.pdf' : null,
    );

    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.fileNotFound:
        throw Exception('Không tìm thấy file hóa đơn PDF trên thiết bị.');
      case ResultType.noAppToOpen:
        throw Exception('Không tìm thấy ứng dụng đọc PDF trên thiết bị.');
      case ResultType.permissionDenied:
        throw Exception('Ứng dụng không có quyền mở file PDF này.');
      case ResultType.error:
        throw Exception(
          result.message.trim().isNotEmpty
              ? 'Không mở được file PDF: ${result.message.trim()}'
              : 'Không mở được file PDF trên thiết bị.',
        );
    }
  }

  static Future<void> openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        (!uri.isScheme('http') && !uri.isScheme('https')) ||
        uri.host.isEmpty) {
      throw Exception('Liên kết hóa đơn không hợp lệ.');
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw Exception('Không thể mở liên kết hóa đơn trên trình duyệt.');
    }
  }

  static String _sanitizePdfFileName(String rawName) {
    final base = rawName.trim().split(RegExp(r'[/\\]')).last;
    var safe = base.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    safe = safe.replaceAll(RegExp(r'_+'), '_');
    safe = safe.replaceAll(RegExp(r'^\.+'), '');
    if (safe.toLowerCase().endsWith('.pdf')) {
      safe = safe.substring(0, safe.length - 4);
    }
    safe = safe.replaceAll(RegExp(r'^[._-]+|[._-]+$'), '');
    if (safe.isEmpty) {
      safe = 'hoa_don_dien_tu';
    }
    if (safe.length > 120) {
      safe = safe.substring(0, 120);
    }
    return '$safe.pdf';
  }
}
