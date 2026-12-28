import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ElectronicInvoiceConfig {
  ElectronicInvoiceConfig._();

  static const String listUrl =
      'https://portal.tnut.edu.vn/api/rms/w-locdshoadondientu';
  static const String downloadVnptUrl =
      'https://portal.tnut.edu.vn/api/rms/w-taihoadondientuvnpt';
}

class ElectronicInvoiceItem {
  const ElectronicInvoiceItem({
    required this.maSinhVien,
    required this.tenDayDu,
    required this.ngaySinh,
    required this.maLop,
    required this.idPhieuThu,
    required this.soHoaDon,
    required this.tienPhieuThu,
    required this.ngayThuChi,
    required this.ngayLapHoaDon,
    required this.nguoiLapHoaDon,
    required this.hocKy,
    required this.ghiChu,
  });

  final String maSinhVien;
  final String tenDayDu;
  final String ngaySinh;
  final String maLop;
  final String idPhieuThu; // Giữ kiểu String vì là số nguyên âm 64-bit
  final String soHoaDon;
  final double tienPhieuThu;
  final DateTime? ngayThuChi;
  final DateTime? ngayLapHoaDon;
  final String nguoiLapHoaDon;
  final int hocKy;
  final String ghiChu;

  DateTime? get effectiveDate => ngayLapHoaDon ?? ngayThuChi;

  factory ElectronicInvoiceItem.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['tien_phieu_thu'];
    final double amount = rawAmount is num
        ? rawAmount.toDouble()
        : (double.tryParse(rawAmount?.toString() ?? '') ?? 0);

    final rawSemester = json['hoc_ky'];
    final int semester = rawSemester is num
        ? rawSemester.toInt()
        : (int.tryParse(rawSemester?.toString() ?? '') ?? 0);

    return ElectronicInvoiceItem(
      maSinhVien: json['ma_sinh_vien']?.toString() ?? '',
      tenDayDu: json['ten_day_du']?.toString() ?? '',
      ngaySinh: json['ngay_sinh']?.toString() ?? '',
      maLop: json['ma_lop']?.toString() ?? '',
      idPhieuThu: json['id_phieu_thu']?.toString() ?? '',
      soHoaDon: json['so_hoa_don']?.toString() ?? '',
      tienPhieuThu: amount,
      ngayThuChi: DateTime.tryParse(json['ngay_thu_chi']?.toString() ?? ''),
      ngayLapHoaDon:
          DateTime.tryParse(json['ngay_lap_hoa_don']?.toString() ?? ''),
      nguoiLapHoaDon: json['nguoi_lap_hoa_don']?.toString() ?? '',
      hocKy: semester,
      ghiChu: json['ghi_chu']?.toString() ?? '',
    );
  }
}

class ElectronicInvoiceList {
  const ElectronicInvoiceList({
    required this.totalItems,
    required this.totalPages,
    required this.isViettel,
    required this.isVnpt,
    required this.isMisa,
    required this.isWintech,
    required this.isDreamsoft,
    required this.items,
  });

  final int totalItems;
  final int totalPages;
  final bool isViettel;
  final bool isVnpt;
  final bool isMisa;
  final bool isWintech;
  final bool isDreamsoft;
  final List<ElectronicInvoiceItem> items;

  String get providerName {
    if (isVnpt) return 'VNPT';
    if (isViettel) return 'Viettel';
    if (isMisa) return 'MISA';
    if (isWintech) return 'Wintech';
    if (isDreamsoft) return 'Dreamsoft';
    return '';
  }

  factory ElectronicInvoiceList.fromJson(Map<String, dynamic> json) {
    final rawList = json['ds_hoa_don_dien_tu'];
    final items = rawList is List
        ? rawList
            .whereType()
            .map(
              (e) => ElectronicInvoiceItem.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : <ElectronicInvoiceItem>[];

    final rawTotal = json['total_items'];
    final totalItems = rawTotal is num
        ? rawTotal.toInt()
        : (int.tryParse(rawTotal?.toString() ?? '') ?? items.length);

    final rawPages = json['total_pages'];
    final totalPages = rawPages is num
        ? rawPages.toInt()
        : (int.tryParse(rawPages?.toString() ?? '') ?? 1);

    return ElectronicInvoiceList(
      totalItems: totalItems,
      totalPages: totalPages < 1 ? 1 : totalPages,
      isViettel: json['is_viettel'] == true,
      isVnpt: json['is_vnpt'] == true,
      isMisa: json['is_misa'] == true,
      isWintech: json['is_wintech'] == true,
      isDreamsoft: json['is_dreamsoft'] == true,
      items: items,
    );
  }
}

enum ElectronicInvoicePayloadType { pdf, url, html, unknown }

class ElectronicInvoiceDownloadResult {
  const ElectronicInvoiceDownloadResult({
    required this.type,
    required this.fileName,
    required this.contentType,
    required this.statusCode,
    this.pdfBytes,
    this.url,
    this.rawText,
  });

  final ElectronicInvoicePayloadType type;
  final String fileName;
  final String contentType;
  final int statusCode;
  final Uint8List? pdfBytes;
  final String? url;
  final String? rawText;
}

class ElectronicInvoiceService {
  const ElectronicInvoiceService(this.dio);

  final Dio dio;

  Future<ElectronicInvoiceList> fetchInvoices({
    int hocKy = 0, // 0 = lấy tất cả các kỳ
    String timKiem = '',
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        ElectronicInvoiceConfig.listUrl,
        data: <String, dynamic>{
          'filter': <String, dynamic>{
            'hoc_ky': hocKy,
            'tim_kiem': timKiem,
          },
          'additional': <String, dynamic>{
            'paging': <String, dynamic>{
              'limit': limit,
              'page': page,
            },
            'ordering': >[
              <String, dynamic>{'name': 'hoc_ky', 'order_type': 1},
              <String, dynamic>{'name': 'so_hoa_don', 'order_type': 0},
            ],
          },
        },
        options: Options(
          receiveTimeout: const Duration(seconds: 25),
        ),
      );

      final body = _parseMap(response.data);
      if (body['result'] != true || body['data'] is! Map) {
        final message = body['message']?.toString().trim();
        throw Exception(
          message != null && message.isNotEmpty
              ? message
              : 'Không tải được danh sách hóa đơn (code: ${body['code'] ?? 'unknown'}).',
        );
      }

      return ElectronicInvoiceList.fromJson(
        Map<String, dynamic>.from(body['data'] as Map),
      );
    } on DioException catch (e) {
      throw Exception(
        _mapDioError(e, fallback: 'Không tải được danh sách hóa đơn điện tử.'),
      );
    }
  }

  Future<ElectronicInvoiceList> fetchAllInvoices({
    int hocKy = 0,
    String timKiem = '',
    int pageSize = 50,
    int maxPages = 5,
  }) async {
    final first = await fetchInvoices(
      hocKy: hocKy,
      timKiem: timKiem,
      page: 1,
      limit: pageSize,
    );

    if (first.totalPages <= 1) return first;

    final allItems = <ElectronicInvoiceItem>[...first.items];
    final targetPages = first.totalPages > maxPages ? maxPages : first.totalPages;

    for (var page = 2; page <= targetPages; page++) {
      final next = await fetchInvoices(
        hocKy: hocKy,
        timKiem: timKiem,
        page: page,
        limit: pageSize,
      );
      allItems.addAll(next.items);
    }

    return ElectronicInvoiceList(
      totalItems: first.totalItems,
      totalPages: first.totalPages,
      isViettel: first.isViettel,
      isVnpt: first.isVnpt,
      isMisa: first.isMisa,
      isWintech: first.isWintech,
      isDreamsoft: first.isDreamsoft,
      items: allItems,
    );
  }

  Future<ElectronicInvoiceDownloadResult> downloadVnptInvoice(
    ElectronicInvoiceItem item,
  ) async {
    final encodedId = Uri.encodeComponent(item.idPhieuThu);
    final encodedNote = Uri.encodeComponent(item.ghiChu);
    final url =
        '${ElectronicInvoiceConfig.downloadVnptUrl}?id_phieu_thu=$encodedId&ghi_chu=$encodedNote';

    Response<List<int>> response;
    try {
      response = await dio.post<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // Dự phòng nếu server IIS yêu cầu body/content-type cho POST
      if (status == 411 || status == 415) {
        try {
          response = await dio.post<List<int>>(
            url,
            data: const <String, dynamic>{},
            options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 30),
            ),
          );
        } on DioException catch (retryError) {
          throw Exception(
            _mapDioError(
              retryError,
              fallback: 'Không tải được hóa đơn VNPT.',
            ),
          );
        }
      } else {
        throw Exception(
          _mapDioError(e, fallback: 'Không tải được hóa đơn VNPT.'),
        );
      }
    }

    final rawBytes = response.data;
    if (rawBytes == null || rawBytes.isEmpty) {
      throw Exception('Cổng trường không trả về dữ liệu hóa đơn.');
    }

    final bytes = Uint8List.fromList(rawBytes);
    final contentType =
        (response.headers.value('content-type') ?? '').toLowerCase();
    final statusCode = response.statusCode ?? 200;
    final fileName = _buildSafeFileName(item);

    return _parseDownloadResponse(
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
      statusCode: statusCode,
    );
  }

  static ElectronicInvoiceDownloadResult _parseDownloadResponse({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    required int statusCode,
  }) {
    // 1. Trả thẳng file PDF binary (chịu được trường hợp dính BOM/khoảng trắng đầu)
    final pdfOffset = _indexOfPdfHeader(bytes);
    if (pdfOffset >= 0 || contentType.contains('application/pdf')) {
      final cleanBytes = pdfOffset > 0 ? bytes.sublist(pdfOffset) : bytes;
      return ElectronicInvoiceDownloadResult(
        type: ElectronicInvoicePayloadType.pdf,
        fileName: fileName,
        contentType: contentType,
        statusCode: statusCode,
        pdfBytes: Uint8List.fromList(cleanBytes),
      );
    }

    // 2. Giải mã text để tự nhận diện JSON (base64/link), raw base64, URL hoặc HTML
    final rawText = utf8.decode(bytes, allowMalformed: true).trim();
    if (rawText.isEmpty) {
      throw Exception('Phản hồi hóa đơn rỗng.');
    }

    // Trường hợp chuỗi nằm trong cặp ngoặc kép kiểu JSON string
    if (rawText.startsWith('"') && rawText.endsWith('"')) {
      try {
        final decoded = jsonDecode(rawText);
        if (decoded is String) {
          final parsed = _extractFromString(
            decoded,
            fileName: fileName,
            contentType: contentType,
            statusCode: statusCode,
          );
          if (parsed != null) return parsed;
        }
      } catch (_) {}
    }

    // Trường hợp JSON object/array
    if (rawText.startsWith('{') || rawText.startsWith('[')) {
      try {
        final decoded = jsonDecode(rawText);
        final parsed = _extractFromJson(
          decoded,
          fileName: fileName,
          contentType: contentType,
          statusCode: statusCode,
          depth: 0,
        );
        if (parsed != null) return parsed;
      } catch (_) {}
    }

    // Trường hợp raw string là URL, Base64 PDF hoặc HTML
    final directParsed = _extractFromString(
      rawText,
      fileName: fileName,
      contentType: contentType,
      statusCode: statusCode,
    );
    if (directParsed != null) return directParsed;

    // 3. Không khớp định dạng chuẩn -> trả raw để hiện khung xem nhanh + nút copy
    return ElectronicInvoiceDownloadResult(
      type: ElectronicInvoicePayloadType.unknown,
      fileName: fileName,
      contentType: contentType,
      statusCode: statusCode,
      rawText: rawText,
    );
  }

  static ElectronicInvoiceDownloadResult? _extractFromJson(
    dynamic node, {
    required String fileName,
    required String contentType,
    required int statusCode,
    required int depth,
  }) {
    if (depth > 4 || node == null) return null;

    if (node is String) {
      return _extractFromString(
        node,
        fileName: fileName,
        contentType: contentType,
        statusCode: statusCode,
      );
    }

    if (node is List) {
      // Dự phòng trường hợp API trả mảng byte số nguyên
      if (node.isNotEmpty && node.every((e) => e is int && e >= 0 && e <= 255)) {
        final candidate = Uint8List.fromList(node.cast<int>());
        final offset = _indexOfPdfHeader(candidate);
        if (offset >= 0) {
          return ElectronicInvoiceDownloadResult(
            type: ElectronicInvoicePayloadType.pdf,
            fileName: fileName,
            contentType: contentType,
            statusCode: statusCode,
            pdfBytes: Uint8List.fromList(
              offset == 0 ? candidate : candidate.sublist(offset),
            ),
          );
        }
      }
      for (final item in node) {
        final found = _extractFromJson(
          item,
          fileName: fileName,
          contentType: contentType,
          statusCode: statusCode,
          depth: depth + 1,
        );
        if (found != null) return found;
      }
      return null;
    }

    if (node is Map) {
      const priorityKeys = <String>[
        'url',
        'link',
        'download_url',
        'file_url',
        'pdf_url',
        'file',
        'file_base64',
        'base64',
        'pdf',
        'bytes',
        'file_data',
        'content',
        'data',
        'result_data',
        'ket_qua',
      ];

      for (final key in priorityKeys) {
        if (node.containsKey(key)) {
          final found = _extractFromJson(
            node[key],
            fileName: fileName,
            contentType: contentType,
            statusCode: statusCode,
            depth: depth + 1,
          );
          if (found != null) return found;
        }
      }

      for (final value in node.values) {
        final found = _extractFromJson(
          value,
          fileName: fileName,
          contentType: contentType,
          statusCode: statusCode,
          depth: depth + 1,
        );
        if (found != null) return found;
      }
    }

    return null;
  }

  static ElectronicInvoiceDownloadResult? _extractFromString(
    String input, {
    required String fileName,
    required String contentType,
    required int statusCode,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if ((lower.startsWith('http://') || lower.startsWith('https://')) &&
        !trimmed.contains('\n') &&
        !trimmed.contains('\r')) {
      return ElectronicInvoiceDownloadResult(
        type: ElectronicInvoicePayloadType.url,
        fileName: fileName,
        contentType: contentType,
        statusCode: statusCode,
        url: trimmed,
        rawText: trimmed,
      );
    }

    final pdfBytes = _tryDecodePdfBase64(trimmed);
    if (pdfBytes != null) {
      return ElectronicInvoiceDownloadResult(
        type: ElectronicInvoicePayloadType.pdf,
        fileName: fileName,
        contentType: contentType,
        statusCode: statusCode,
        pdfBytes: pdfBytes,
      );
    }

    if (lower.startsWith('<!doctype html') ||
        lower.startsWith('<html') ||
        (contentType.contains('text/html') && lower.contains('<body'))) {
      return ElectronicInvoiceDownloadResult(
        type: ElectronicInvoicePayloadType.html,
        fileName: fileName,
        contentType: contentType,
        statusCode: statusCode,
        rawText: trimmed,
      );
    }

    return null;
  }

  static Uint8List? _tryDecodePdfBase64(String input) {
    var normalized = input.trim();
    if (normalized.isEmpty) return null;

    final lower = normalized.toLowerCase();
    if (lower.startsWith('data:application/pdf;base64,')) {
      normalized = normalized.substring('data:application/pdf;base64,'.length);
    } else if (lower.startsWith('data:') && lower.contains(';base64,')) {
      normalized = normalized.substring(lower.indexOf(';base64,') + 8);
    }

    normalized = normalized.replaceAll(RegExp(r'\s+'), '');
    if (normalized.length < 16 ||
        normalized.startsWith('http://') ||
        normalized.startsWith('https://') ||
        normalized.contains('{') ||
        normalized.contains('<') ||
        normalized.contains(':')) {
      return null;
    }

    normalized = normalized.replaceAll('-', '+').replaceAll('_', '/');
    try {
      final decoded = base64Decode(base64.normalize(normalized));
      final offset = _indexOfPdfHeader(decoded);
      if (offset >= 0) {
        return Uint8List.fromList(
          offset == 0 ? decoded : decoded.sublist(offset),
        );
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static int _indexOfPdfHeader(List<int> bytes) {
    if (bytes.length < 4) return -1;
    final maxStart = bytes.length > 68 ? 64 : bytes.length - 4;
    for (var i = 0; i <= maxStart; i++) {
      if (bytes[i] == 0x25 && // %
          bytes[i + 1] == 0x50 && // P
          bytes[i + 2] == 0x44 && // D
          bytes[i + 3] == 0x46) {
        // F
        return i;
      }
    }
    return -1;
  }

  static Map<String, dynamic> _parseMap(dynamic raw) {
    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }
    return <String, dynamic>{};
  }

  static String _buildSafeFileName(ElectronicInvoiceItem item) {
    final safeNo = item.soHoaDon.replaceAll(RegExp(r'[^0-9A-Za-z_-]'), '');
    final suffix = safeNo.isEmpty ? item.hocKy.toString() : safeNo;
    return 'hoa_don_${suffix.isEmpty ? 'tnut' : suffix}.pdf';
  }

  static String _mapDioError(DioException e, {required String fallback}) {
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return 'Phiên đăng nhập đã hết hạn hoặc không có quyền truy cập (HTTP $status).';
    }
    if (status != null) {
      return '$fallback (HTTP $status)';
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'Kết nối quá thời gian chờ, vui lòng thử lại.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Không có kết nối mạng tới cổng trường.';
    }
    return e.message?.trim().isNotEmpty == true ? e.message!.trim() : fallback;
  }
}

class SavedInvoiceResult {
  const SavedInvoiceResult({
    required this.displayLocation,
    this.openPath,
  });

  final String displayLocation;
  final String? openPath;
}

class ElectronicInvoiceSection extends StatefulWidget {
  const ElectronicInvoiceSection({
    super.key,
    required this.service,
    this.onSavePdfBytes,
    this.onOpenLocalPdf,
    this.onOpenUrl,
    this.onOpenHtml,
    this.refreshTrigger = 0,
    this.margin = EdgeInsets.zero,
  });

  final ElectronicInvoiceService service;
  final Future<SavedInvoiceResult> Function(Uint8List bytes, String fileName)?
      onSavePdfBytes;
  final Future<void> Function(String path)? onOpenLocalPdf;
  final Future<void> Function(String url)? onOpenUrl;
  final Future<void> Function(String html, String fileName)? onOpenHtml;
  final int refreshTrigger;
  final EdgeInsetsGeometry margin;

  @override
  State<ElectronicInvoiceSection> createState() =>
      _ElectronicInvoiceSectionState();
}

class _ElectronicInvoiceSectionState extends State<ElectronicInvoiceSection> {
  bool _loading = true;
  String? _error;
  ElectronicInvoiceList? _invoiceList;
  final Set<String> _downloadingKeys = <String>{};

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  @override
  void didUpdateWidget(covariant ElectronicInvoiceSection oldWidg