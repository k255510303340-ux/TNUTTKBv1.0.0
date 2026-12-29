class NativePhase3Parsers {
  static String str(dynamic v) => v == null ? '' : v.toString().trim();

  static String stripHtml(dynamic v) {
    return str(v)
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n\s*\n+'), '\n')
        .trim();
  }

  static int toInt(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(str(v)) ?? fallback;
  }

  static double toDouble(dynamic v, {double fallback = 0}) {
    if (v is double) return v;
    if (v is num) return v.toDouble();
    final cleaned = str(v).replaceAll(',', '');
    return double.tryParse(cleaned) ?? fallback;
  }

  static bool toBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = str(v).toLowerCase();
    return s == 'true' || s == '1' || s == 'yes';
  }

  static Map<String, dynamic> asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry('$k', v));
    return const {};
  }

  static List<dynamic> asList(dynamic raw) => raw is List ? raw : const [];
}

class CertificateCategory {
  final String id;
  final String code;
  final String name;
  final String groupName;
  final String note;
  final String receivePlace;
  final double fee;
  final bool requiresFee;
  final bool requiresAttachment;

  const CertificateCategory({
    required this.id,
    required this.code,
    required this.name,
    this.groupName = '',
    this.note = '',
    this.receivePlace = '',
    this.fee = 0,
    this.requiresFee = false,
    this.requiresAttachment = false,
  });

  factory CertificateCategory.fromJson(Map<String, dynamic> json) {
    final fee = NativePhase3Parsers.toDouble(
      json['le_phi'] ?? json['don_gia'] ?? json['so_tien'],
    );
    return CertificateCategory(
      id: NativePhase3Parsers.str(json['id_GiayCN'] ?? json['id']),
      code: NativePhase3Parsers.str(json['ma_GiayCN'] ?? json['ma']),
      name: NativePhase3Parsers.str(json['ten_GiayCN'] ?? json['ten']),
      groupName: NativePhase3Parsers.str(json['ten_nhom_GiayCN']),
      note: NativePhase3Parsers.stripHtml(json['ghi_chu_GiayCN']),
      receivePlace: NativePhase3Parsers.str(json['noi_nhan_GiayCN']),
      fee: fee,
      requiresFee:
          fee > 0 || NativePhase3Parsers.toBool(json['is_tinh_phi']),
      requiresAttachment: NativePhase3Parsers.toBool(
        json['is_batbuoc_fileminhchung'] ??
            json['is_bat_buoc_file_minh_chung'] ??
            json['is_bat_buoc_minh_chung'],
      ),
    );
  }
}

class CertificateRequestItem {
  final String id;
  final String categoryId;
  final String name;
  final String certificateNumber;
  final String registeredAt;
  final String issuedAt;
  final int statusCode;
  final String statusText;
  final String reason;
  final String note;
  final String processingUnit;
  final String receivePlace;
  final double feeAmount;
  final int quantity;
  final bool canPrintOnWeb;
  final String fileUrl;

  const CertificateRequestItem({
    required this.id,
    required this.categoryId,
    required this.name,
    this.certificateNumber = '',
    this.registeredAt = '',
    this.issuedAt = '',
    this.statusCode = 0,
    this.statusText = '',
    this.reason = '',
    this.note = '',
    this.processingUnit = '',
    this.receivePlace = '',
    this.feeAmount = 0,
    this.quantity = 1,
    this.canPrintOnWeb = false,
    this.fileUrl = '',
  });

  bool get canDelete => id.isNotEmpty && id != '0' && statusCode == 0;

  String get displayStatus {
    if (statusText.isNotEmpty) return statusText;
    return switch (statusCode) {
      0 => 'Chờ xử lý',
      1 => 'Đang xử lý',
      2 => 'Đã hoàn thành',
      3 => 'Từ chối',
      _ => 'Trạng thái $statusCode',
    };
  }

  factory CertificateRequestItem.fromJson(Map<String, dynamic> json) {
    final qty = NativePhase3Parsers.toInt(
      json['so_luong_bang_diem'] ?? json['so_luong_dk'],
      fallback: 1,
    );
    return CertificateRequestItem(
      id: NativePhase3Parsers.str(json['id_GiayCN_SV'] ?? json['id']),
      categoryId: NativePhase3Parsers.str(json['id_GiayCN']),
      name: NativePhase3Parsers.str(json['ten_GiayCN'] ?? json['ten_loai_gcn']),
      certificateNumber: NativePhase3Parsers.str(json['so_gcn']),
      registeredAt: NativePhase3Parsers.str(json['ngaydk'] ?? json['ngay_dk']),
      issuedAt: NativePhase3Parsers.str(json['ngay_cap']),
      statusCode: NativePhase3Parsers.toInt(json['trangthai']),
      statusText: NativePhase3Parsers.str(
        json['trang_thai_xu_ly'] ?? json['ten_trang_thai'],
      ),
      reason: NativePhase3Parsers.stripHtml(json['ly_do_dk_gcn']),
      note: NativePhase3Parsers.stripHtml(
        json['ghi_chu'] ?? json['ghi_chu_xu_ly'],
      ),
      processingUnit: NativePhase3Parsers.str(
        json['don_vi_xu_ly'] ?? json['ten_don_vi'],
      ),
      receivePlace: NativePhase3Parsers.str(json['noi_nhan_GiayCN']),
      feeAmount: NativePhase3Parsers.toDouble(
        json['so_tien_thanh_toan'] ?? json['le_phi'],
      ),
      quantity: qty > 0 ? qty : 1,
      canPrintOnWeb: NativePhase3Parsers.toBool(json['is_in_GiayCN_tren_web']),
      fileUrl: NativePhase3Parsers.str(json['urlfile_gcn']),
    );
  }
}

class CertificateGuideFile {
  final bool hasFile;
  final String fileName;
  final String url;
  final String base64Data;

  const CertificateGuideFile({
    required this.hasFile,
    this.fileName = '',
    this.url = '',
    this.base64Data = '',
  });
}

class CertificateBundle {
  final int loaiGcn;
  final bool allSemesters;
  final String semesterLabel;
  final String blockedMessage;
  final bool requireReason;
  final bool hasOnlineFee;
  final bool showPrintButton;
  final bool showProcessingUnit;
  final List<CertificateCategory> categories;
  final List<CertificateRequestItem> requests;

  const CertificateBundle({
    required this.loaiGcn,
    required this.allSemesters,
    this.semesterLabel = '',
    this.blockedMessage = '',
    this.requireReason = false,
    this.hasOnlineFee = false,
    this.showPrintButton = false,
    this.showProcessingUnit = false,
    this.categories = const [],
    this.requests = const [],
  });

  bool get isBlocked => blockedMessage.trim().isNotEmpty;
}

// ---------------------------------------------------------------------------
// KÝ TÚC XÁ (mds/w-*)
// ---------------------------------------------------------------------------

DateTime? parseDormFlexibleDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;

  // Dang ASP.NET: /Date(1756684800000)/ hoac /Date(1756684800000+0700)/
  final msMatch = RegExp(r'/Date\((-?\d+)').firstMatch(s);
  if (msMatch != null) {
    final ms = int.tryParse(msMatch.group(1)!);
    if (ms != null) {
      final dt = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
      return DateTime(dt.year, dt.month, dt.day);
    }
  }

  // Dang ISO: 2026-09-01 hoac 2026-09-01T00:00:00
  final iso = DateTime.tryParse(s);
  if (iso != null) {
    return DateTime(iso.year, iso.month, iso.day);
  }

  // Dang dd/MM/yyyy hoac dd-MM-yyyy (co the kem gio phut)
  final dmy = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})').firstMatch(s);
  if (dmy != null) {
    final d = int.tryParse(dmy.group(1)!);
    final m = int.tryParse(dmy.group(2)!);
    final y = int.tryParse(dmy.group(3)!);
    if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }

  // Dang yyyy/MM/dd
  final ymd = RegExp(r'^(\d{4})[/-](\d{1,2})[/-](\d{1,2})').firstMatch(s);
  if (ymd != null) {
    final y = int.tryParse(ymd.group(1)!);
    final m = int.tryParse(ymd.group(2)!);
    final d = int.tryParse(ymd.group(3)!);
    if (d != null && m != null && y != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }

  return null;
}

String formatDormDateLabel(dynamic raw) {
  final s = NativePhase3Parsers.str(raw);
  if (s.isEmpty) return '';
  final dt = parseDormFlexibleDate(s);
  if (dt == null) return s;
  String p2(int n) => n.toString().padLeft(2, '0');
  return '${p2(dt.day)}/${p2(dt.month)}/${dt.year}';
}

class DormLookupOption {
  final String id;
  final String name;
  final dynamic rawId;

  const DormLookupOption({
    required this.id,
    required this.name,
    this.rawId,
  });

  factory DormLookupOption.fromJson(Map<String, dynamic> json) {
    final raw = json['id'] ??
        json['id_doi_tuong_luu_tru'] ??
        json['id_dien_uu_tien'] ??
        json['id_uu_tien_ktx'] ??
        json['id_chat_luong_phong'] ??
        json['ma'];
    return DormLookupOption(
      id: NativePhase3Parsers.str(raw),
      name: NativePhase3Parsers.str(
        json['name'] ??
            json['ten'] ??
            json['ten_doi_tuong'] ??
            json['ten_dien_uu_tien'] ??
            json['ten_chat_luong_phong'] ??
            json['mo_ta'],
      ),
      rawId: raw,
    );
  }
}

class DormOrderItem {
  final String id;
  final String orderCode;
  final String roomCode;
  final String roomName;
  final String buildingCode;
  final String buildingName;
  final String fromDate;
  final String toDate;
  final String registeredAt;
  final String statusText;
  final String contractNumber;
  final String note;
  final double price;
  final bool canDelete;

  const DormOrderItem({
    required this.id,
    this.orderCode = '',
    this.roomCode = '',
    this.roomName = '',
    this.buildingCode = '',
    this.buildingName = '',
    this.fromDate = '',
    this.toDate = '',
    this.registeredAt = '',
    this.statusText = '',
    this.contractNumber = '',
    this.note = '',
    this.price = 0,
    this.canDelete = false,
  });

  String get displayTitle {
    final room = roomName.isNotEmpty ? roomName : roomCode;
    final bld = buildingName.isNotEmpty ? buildingName : buildingCode;
    if (room.isNotEmpty && bld.isNotEmpty) return '$bld • $room';
    if (room.isNotEmpty) return 'Phòng $room';
    if (bld.isNotEmpty) return bld;
    if (orderCode.isNotEmpty) return 'Đơn #$orderCode';
    return 'Đơn đăng ký KTX';
  }

  factory DormOrderItem.fromJson(Map<String, dynamic> json) {
    final id = NativePhase3Parsers.str(
      json['id_don_ktx'] ?? json['id_don_dang_ky'] ?? json['id'],
    );
    final statusText = NativePhase3Parsers.str(
      json['ten_trang_thai'] ??
          json['trang_thai_don'] ??
          json['trang_thai_duyet'] ??
          json['trang_thai'],
    );
    final rawEditable = json['is_hieu_chinh'] ??
        json['is_duoc_xoa'] ??
        json['cho_phep_xoa'] ??
        json['is_xoa'];
    final statusLower = statusText.toLowerCase();
    final isPending = statusLower.contains('chờ') || statusLower.contains('mới');
    final canDelete = id.isNotEmpty &&
        (rawEditable != null
            ? NativePhase3Parsers.toBool(rawEditable)
            : isPending);

    return DormOrderItem(
      id: id,
      orderCode: NativePhase3Parsers.str(
        json['so_don'] ?? json['ma_don'] ?? json['so_don_ktx'] ?? json['ma_don_ktx'],
      ),
      roomCode: NativePhase3Parsers.str(json['ma_phong_ktx'] ?? json['ma_phong']),
      roomName: NativePhase3Parsers.str(json['ten_phong_ktx'] ?? json['ten_phong']),
      buildingCode: NativePhase3Parsers.str(json['ma_day_ktx'] ?? json['ma_day']),
      buildingName: NativePhase3Parsers.str(
        json['ten_day_ktx'] ?? json['ten_day'] ?? json['ten_toa_nha'],
      ),
      fromDate: formatDormDateLabel(
        json['tu_ngay'] ?? json['tu_ngay_lt'] ?? json['ngay_bat_dau'],
      ),
      toDate: formatDormDateLabel(
        json['den_ngay'] ?? json['den_ngay_lt'] ?? json['ngay_ket_thuc'],
      ),
      registeredAt: formatDormDateLabel(
        json['ngay_dang_ky'] ?? json['ngay_dk'] ?? json['ngay_tao'],
      ),
      statusText: statusText,
      contractNumber: NativePhase3Parsers.str(json['so_hd'] ?? json['so_hop_dong']),
      note: NativePhase3Parsers.stripHtml(json['ghi_chu'] ?? json['ly_do']),
      price: NativePhase3Parsers.toDouble(
        json['don_gia'] ?? json['tong_tien'] ?? json['thanh_tien'],
      ),
      canDelete: canDelete,
    );
  }
}

class DormExtensionInfo {
  final bool isVisible;
  final String contractId;
  final String contractNumber;
  final String roomCode;
  final String fromDate;
  final String toDate;
  final String notice;
  final int statusCode;
  final Map<String, dynamic> raw;

  const DormExtensionInfo({
    this.isVisible = false,
    this.contractId = '',
    this.contractNumber = '',
    this.roomCode = '',
    this.fromDate = '',
    this.toDate = '',
    this.notice = '',
    this.statusCode = 0,
    this.raw = const {},
  });

  factory DormExtensionInfo.fromJson(
    Map<String, dynamic> json, {
    String notice = '',
  }) {
    return DormExtensionInfo(
      isVisible: NativePhase3Parsers.toBool(json['is_hien_thi']),
      contractId: NativePhase3Parsers.str(json['id_hop_dong']),
      contractNumber: NativePhase3Parsers.str(json['so_hd']),
      roomCode: NativePhase3Parsers.str(json['ma_phong_ktx']),
      fromDate: formatDormDateLabel(json['tu_ngay']),
      toDate: formatDormDateLabel(json['den_ngay']),
      notice: NativePhase3Parsers.stripHtml(notice),
      statusCode: NativePhase3Parsers.toInt(json['trang_thai_gia_han']),
      raw: Map<String, dynamic>.from(json),
    );
  }
}

class DormRoomOption {
  final String roomId;
  final String buildingCode;
  final String buildingName;
  final String roomCode;
  final String roomName;
  final int floor;
  final int capacity;
  final int availableSlots;
  final double price;
  final String qualityName;
  final String genderText;
  final Map<String, dynamic> raw;

  const DormRoomOption({
    required this.roomId,
    this.buildingCode = '',
    this.buildingName = '',
    this.roomCode = '',
    this.roomName = '',
    this.floor = 0,
    this.capacity = 0,
    this.availableSlots = 0,
    this.price = 0,
    this.qualityName = '',
    this.genderText = '',
    this.raw = const {},
  });

  String get displayName {
    final bld = buildingName.isNotEmpty ? buildingName : buildingCode;
    final room = roomName.isNotEmpty ? roomName : roomCode;
    if (bld.isNotEmpty && room.isNotEmpty) return '$bld • $room';
    if (room.isNotEmpty) return 'Phòng $room';
    return bld.isNotEmpty ? bld : 'Phòng KTX';
  }

  factory DormRoomOption.fromJson(Map<String, dynamic> json) {
    final cap = NativePhase3Parsers.toInt(
      json['so_cho'] ??
          json['so_giuong'] ??
          json['suc_chua'] ??
          json['sl_toi_da'] ??
          json['tong_so_cho'],
    );
    final used = NativePhase3Parsers.toInt(
      json['so_cho_da_o'] ??
          json['da_dang_ky'] ??
          json['sl_da_dk'] ??
          json['so_cho_da_dk'],
    );
    final rawAvail = json['so_cho_trong'] ??
        json['con_trong'] ??
        json['sl_con_lai'] ??
        json['so_giuong_trong'] ??
        json['so_cho_con_lai'];
    final avail = rawAvail != null
        ? NativePhase3Parsers.toInt(rawAvail)
        : (cap > 0 ? (cap - used).clamp(0, cap) : 0);

    return DormRoomOption(
      roomId: NativePhase3Parsers.str(
        json['id_phong_ktx'] ?? json['id_phong'] ?? json['id'],
      ),
      buildingCode: NativePhase3Parsers.str(json['ma_day_ktx'] ?? json['ma_day']),
      buildingName: NativePhase3Parsers.str(
        json['ten_day_ktx'] ?? json['ten_day'] ?? json['ten_toa_nha'],
      ),
      roomCode: NativePhase3Parsers.str(json['ma_phong_ktx'] ?? json['ma_phong']),
      roomName: NativePhase3Parsers.str(json['ten_phong_ktx'] ?? json['ten_phong']),
      floor: NativePhase3Parsers.toInt(json['tang_phong'] ?? json['tang']),
      capacity: cap,
      availableSlots: avail,
      price: NativePhase3Parsers.toDouble(
        json['don_gia'] ?? json['gia_phong'] ?? json['don_gia_thang'],
      ),
      qualityName: NativePhase3Parsers.str(
        json['ten_chat_luong_phong'] ?? json['chat_luong_phong'] ?? json['loai_phong'],
      ),
      genderText: NativePhase3Parsers.str(
        json['ten_gioi_tinh'] ?? json['gioi_tinh'] ?? json['phai_text'],
      ),
      raw: Map<String, dynamic>.from(json),
    );
  }
}

class DormBundle {
  final String studentId;
  final bool isCurrentlyStaying;
  final bool isWholeRoomMode;
  final bool isOpenWithoutDate;
  final bool isFixedDateRange;
  final String fixedStartDate;
  final String fixedEndDate;
  final int? pricingMode;
  final String statusNotice;
  final List<DormOrderItem> orders;
  final DormExtensionInfo? extensionInfo;
  final List<DormLookupOption> residentTypes;
  final List<DormLookupOption> priorityTypes;
  final List<DormLookupOption> roomQualities;

  const DormBundle({
    required this.studentId,
    this.isCurrentlyStaying = false,
    this.isWholeRoomMode = false,
    this.isOpenWithoutDate = false,
    this.isFixedDateRange = false,
    this.fixedStartDate = '',
    this.fixedEndDate = '',
    this.pricingMode,
    this.statusNotice = '',
    this.orders = const [],
    this.extensionInfo,
    this.residentTypes = const [],
    this.priorityTypes = const [],
    this.roomQualities = const [],
  });

  bool get isRegistrationClosed => statusNotice.trim().isNotEmpty;
}
