import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:tnut_student_app/features/portal/electronic_invoice_file_helper.dart';

Future<String> openPortalPdfBytes(Uint8List bytes, String fileName) async {
  final dir = await getTemporaryDirectory();
  final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
  final finalName = safeName.toLowerCase().endsWith('.pdf')
      ? safeName
      : '$safeName.pdf';
  final file = File('${dir.path}${Platform.pathSeparator}$finalName');
  await file.writeAsBytes(bytes, flush: true);
  await ElectronicInvoiceFileHelper.openLocalPdf(file.path);
  return file.path;
}