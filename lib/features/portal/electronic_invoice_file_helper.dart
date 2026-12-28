import 'dart:io';
import 'dart:typed_data';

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
    final safeName = fileName.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
    final finalName =
        safeName.toLowerCase().endsWith('.pdf') ? safeName : '$safeName.pdf';

    if (Platform.isAndroid) {
      // Lưu thêm bản tạm để nút "Mở file" trên SnackBar mở được trực tiếp
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$finalName');
      await tempFile.writeAsBytes(bytes, flush: true);

      try {
        final savedLocation = await _channel.invokeMethod<String>(
          'saveToDownloads',
          <String, dynamic>{
            'fileName': finalName,
            'bytes': bytes,
            'mimeType': 'application/pdf',
          },
        );
        if (savedLocation != null && savedLocation.isNotEmpty) {
          return SavedInvoiceResult(
            displayLocation: savedLocation,
            openPath: tempFile.path,
          );
        }
      } on MissingPluginException {
        // Phòng trường hợp chưa cập nhật MainActivity.kt
        final docsDir = await getApplicationDocumentsDirectory();
        final fallbackFile = File('${docsDir.path}/$finalName');
        await fallbackFile.writeAsBytes(bytes, flush: true);
        return SavedInvoiceResult(
          displayLocation: fallbackFile.path,
          openPath: fallbackFile.path,
        );
      } on PlatformException catch (e) {
        throw Exception(e.message ?? 'Không lưu được hóa đơn vào Tải xuống.');
      }

      throw Exception('Không lưu được hóa đơn vào thư mục Tải xuống.');
    }

    // iOS & nền tảng khác: lưu vào Documents để giữ vĩnh viễn và hiện trong app Tệp
    final docsDir = await getApplicationDocumentsDirectory();
    final file = File('${docsDir.path}/$finalName');
    await file.writeAsBytes(bytes, flush: true);

    return SavedInvoiceResult(
      displayLocation: Platform.isIOS
          ? 'Tệp → Trên iPhone của tôi ($finalName)'
          : file.path,
      openPath: file.path,
    );
  }

  static Future<void> openLocalPdf(String path) async {
    final result = await OpenFilex.open(path, type: 'application/pdf');
    if (result.type != ResultType.done) {
      throw Exception(
        result.message.isNotEmpty
            ? 'Không mở được file PDF: ${result.message}'
            : 'Không tìm thấy ứng dụng đọc PDF trên thiết bị.',
      );
    }
  }

  static Future<void> openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      throw Exception('Liên kết hóa đơn không hợp lệ.');
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw Exception('Không thể mở liên kết hóa đơn trên trình duyệt.');
    }
  }
}