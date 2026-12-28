import 'dart:convert';
import 'package:dio/dio.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';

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
  const ElectronicInvoiceService(
    this.dio, {
    String? listUrl,
    String? downloadVnptUrl,
  })  : _listUrl = listUrl,
        _downloadVnptUrl = downloadVnptUrl;

  final Dio dio;
  final String? _listUrl;
  final String? _downloadVnptUrl;

  String get listUrl =>
      (_listUrl != null && _listUrl.trim().isNotEmpty)
          ? _listUrl.trim()
          : ElectronicInvoiceConfig.listUrl;

  String get downloadVnptUrl =>
      (_downloadVnptUrl != null && _downloadVnptUrl.trim().isNotEmpty)
          ? _downloadVnptUrl.trim()
          : ElectronicInvoiceConfig.downloadVnptUrl;

  Future<ElectronicInvoiceList> fetchInvoices({
    int hocKy = 0, // 0 = lấy tất cả các kỳ
    String timKiem = '',
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        listUrl,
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
            'ordering': [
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
    final targetPages =
        first.totalPages > maxPages ? maxPages : first.totalPages;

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
    final url = '$downloadVnptUrl?id_phieu_thu=$encodedId&ghi_chu=$encodedNote';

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
      // Dự phòng nếu server IIS yêu cầu body JSON cho POST
      if (status == 400 || status == 411 || status == 415) {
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

    final rawText = utf8.decode(bytes, allowMalformed: true).trim();
    if (rawText.isEmpty) {
      throw Exception('Phản hồi hóa đơn rỗng.');
    }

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

    final directParsed = _extractFromString(
      rawText,
      fileName: fileName,
      contentType: contentType,
      statusCode: statusCode,
    );
    if (directParsed != null) return directParsed;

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
      if (node.isNotEmpty &&
          node.every((e) => e is int && e >= 0 && e <= 255)) {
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
    this.accentColor,
    this.onSavePdfBytes,
    this.onOpenLocalPdf,
    this.onOpenUrl,
    this.onOpenHtml,
    this.refreshTrigger = 0,
    this.margin = EdgeInsets.zero,
  });

  final ElectronicInvoiceService service;
  final Color? accentColor;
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
  void didUpdateWidget(covariant ElectronicInvoiceSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger ||
        oldWidget.service.listUrl != widget.service.listUrl) {
      _loadInvoices();
    }
  }

  Future<void> _loadInvoices() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.service.fetchAllInvoices();
      if (!mounted) return;
      setState(() {
        _invoiceList = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _handleDownload(ElectronicInvoiceItem item) async {
    final list = _invoiceList;
    if (list == null) return;

    if (!list.isVnpt) {
      final provider = list.providerName.isEmpty
          ? 'không xác định'
          : list.providerName;
      _showSnackBar(
        'Hiện chưa hỗ trợ tải trực tiếp từ nhà cung cấp $provider.',
        isError: true,
      );
      return;
    }

    final key = item.idPhieuThu.isNotEmpty ? item.idPhieuThu : item.soHoaDon;
    if (_downloadingKeys.contains(key)) return;

    setState(() => _downloadingKeys.add(key));
    try {
      final result = await widget.service.downloadVnptInvoice(item);
      if (!mounted) return;

      switch (result.type) {
        case ElectronicInvoicePayloadType.pdf:
          if (widget.onSavePdfBytes != null && result.pdfBytes != null) {
            final saved = await widget.onSavePdfBytes!(
              result.pdfBytes!,
              result.fileName,
            );
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Đã tải về: ${saved.displayLocation}'),
                behavior: SnackBarBehavior.floating,
                action: (widget.onOpenLocalPdf != null &&
                        saved.openPath != null)
                    ? SnackBarAction(
                        label: 'Mở file',
                        onPressed: () async {
                          try {
                            await widget.onOpenLocalPdf!(saved.openPath!);
                          } catch (err) {
                            _showSnackBar(
                              err.toString().replaceFirst('Exception: ', ''),
                              isError: true,
                            );
                          }
                        },
                      )
                    : null,
              ),
            );
          } else {
            final kb =
                ((result.pdfBytes?.length ?? 0) / 1024).toStringAsFixed(1);
            await _showRawPreviewSheet(
              title: 'Đã tải file PDF ($kb KB)',
              subtitle:
                  'File ${result.fileName} đã sẵn sàng. Gắn onSavePdfBytes để lưu về máy.',
              contentType: result.contentType,
              statusCode: result.statusCode,
              rawText: 'Đã nhận ${result.pdfBytes?.length ?? 0} bytes PDF.',
            );
          }
          break;
        case ElectronicInvoicePayloadType.url:
          final link = result.url ?? '';
          if (widget.onOpenUrl != null && link.isNotEmpty) {
            await widget.onOpenUrl!(link);
          } else {
            await _showRawPreviewSheet(
              title: 'Liên kết hóa đơn điện tử',
              subtitle: 'Chạm "Sao chép" hoặc gắn onOpenUrl để mở trình duyệt.',
              contentType: result.contentType,
              statusCode: result.statusCode,
              rawText: link,
            );
          }
          break;
        case ElectronicInvoicePayloadType.html:
          if (widget.onOpenHtml != null && result.rawText != null) {
            await widget.onOpenHtml!(
              result.rawText!,
              result.fileName.replaceAll('.pdf', '.html'),
            );
          } else {
            await _showRawPreviewSheet(
              title: 'Phản hồi dạng HTML',
              subtitle:
                  'API trả về HTML thay vì PDF trực tiếp. Sao chép đoạn dưới để bổ sung parser.',
              contentType: result.contentType,
              statusCode: result.statusCode,
              rawText: result.rawText ?? '',
            );
          }
          break;
        case ElectronicInvoicePayloadType.unknown:
          await _showRawPreviewSheet(
            title: 'Chưa nhận diện định dạng hóa đơn',
            subtitle:
                'Sao chép nội dung bên dưới để bổ sung parser đúng cho phản hồi này.',
            contentType: result.contentType,
            statusCode: result.statusCode,
            rawText: result.rawText ?? '',
          );
          break;
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingKeys.remove(key));
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFFB45309) : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    _showSnackBar('Đã sao chép $label.');
  }

  Future<void> _showRawPreviewSheet({
    required String title,
    required String subtitle,
    required String contentType,
    required int statusCode,
    required String rawText,
  }) async {
    final preview =
        rawText.length > 4000 ? '${rawText.substring(0, 4000)}\n...' : rawText;
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: LiquidGlassCard(
            borderRadius: 26,
            blur: 24,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'HTTP $statusCode • ${contentType.isEmpty ? 'không rõ content-type' : contentType}',
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 240),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.16),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        preview,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Đóng'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: rawText),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _showSnackBar('Đã sao chép phản hồi.');
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Sao chép'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor ?? scheme.primary;
    final list = _invoiceList;
    final provider = list?.providerName ?? '';

    return Padding(
      padding: widget.margin,
      child: LiquidGlassCard(
        borderRadius: 24,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.receipt_long_rounded,
                  color: accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Hóa đơn điện tử',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (list != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${list.items.length}',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (provider.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      provider,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                IconButton(
                  onPressed: _loading ? null : _loadInvoices,
                  tooltip: 'Tải lại',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: scheme.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            _buildBody(scheme, accent),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ColorScheme scheme, Color accent) {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: accent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Đang tải hóa đơn điện tử...',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFD97706),
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadInvoices,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    final items = _invoiceList?.items ?? const <ElectronicInvoiceItem>[];
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.inbox_rounded,
              color: scheme.onSurfaceVariant,
              size: 34,
            ),
            const SizedBox(height: 8),
            Text(
              'Hiện chưa có hóa đơn điện tử nào.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < items.length; i++) ...<Widget>[
          _buildInvoiceCard(items[i], scheme, accent),
          if (i < items.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildInvoiceCard(
    ElectronicInvoiceItem item,
    ColorScheme scheme,
    Color accent,
  ) {
    final key = item.idPhieuThu.isNotEmpty ? item.idPhieuThu : item.soHoaDon;
    final isDownloading = _downloadingKeys.contains(key);
    final title = item.ghiChu.trim().isEmpty ? 'Hóa đơn điện tử' : item.ghiChu;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _formatVnd(item.tienPhieuThu),
                style: TextStyle(
                  color: accent,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              if (item.hocKy > 0) ...<Widget>[
                Text(
                  'Kỳ thu: ${item.hocKy}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
                Text(
                  '  •  ',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                    fontSize: 12.5,
                  ),
                ),
              ],
              Expanded(
                child: Text(
                  'Số HĐ: ${item.soHoaDon.isEmpty ? '—' : item.soHoaDon}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ),
              if (item.soHoaDon.isNotEmpty)
                InkWell(
                  onTap: () => _copyText(item.soHoaDon, 'số hóa đơn'),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Lập HĐ: ${_formatDateTime(item.effectiveDate)}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: FilledButton.icon(
              onPressed: isDownloading ? null : () => _handleDownload(item),
              icon: isDownloading
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 17),
              label: Text(
                isDownloading ? 'Đang tải về...' : 'Tải PDF',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatVnd(double value) {
    final isNegative = value < 0;
    final digits = value.abs().round().toString();
    final formatted = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return '${isNegative ? '-' : ''}$formatted \u0111';
  }

  static String _formatDateTime(DateTime? dt) {
    if (dt == null) return '\u2014';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }
}
