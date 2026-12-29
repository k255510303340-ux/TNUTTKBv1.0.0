typedef JsonMap = Map<String, dynamic>;

class NativePhase2Parsers {
  static String str(dynamic v) => v == null ? '' : v.toString().trim();

  static int toInt(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(str(v)) ?? fallback;
  }

  static double toDouble(dynamic v, {double fallback = 0}) {
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(str(v).replaceAll(',', '.')) ?? fallback;
  }

  static bool toBool(dynamic v, {bool fallback = false}) {
    if (v is bool) return v;
    final s = str(v).toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return fallback;
  }

  static Map<String, dynamic> toMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return v.map((k, val) => MapEntry('$k', val));
    return const {};
  }

  static List<JsonMap> toMapList(dynamic v) {
    if (v is! List) return const [];
    return v.map(toMap).where((m) => m.isNotEmpty).toList();
  }

  static String stripHtml(String raw) {
    if (raw.trim().isEmpty) return '';
    var text = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(r'</(p|div|li|tr|h[1-6])>', caseSensitive: false),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return text.trim();
  }

  static String formatDateText(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '';
    final dt = DateTime.tryParse(s);
    if (dt == null) return s;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (dt.hour == 0 && dt.minute == 0) return '$d/$m/$y';
    return '$d/$m/$y $hh:$mm';
  }
}

// ======================= 1. GỬI Ý KIẾN =======================

class FeedbackCategory {
  final String id;
  final String name;

  const FeedbackCategory({
    required this.id,
    required this.name,
  });

  factory FeedbackCategory.fromJson(Map<String, dynamic> json) {
    final id = NativePhase2Parsers.str(
      json['id'] ?? json['id_phan_loai'] ?? json['ma_phan_loai'],
    );
    final name = NativePhase2Parsers.str(
      json['ten_phan_loai'] ?? json['ten'] ?? json['name'] ?? id,
    );
    return FeedbackCategory(id: id, name: name);
  }
}

class FeedbackItem {
  final String id;
  final String categoryId;
  final String categoryName;
  final String subject;
  final String content;
  final String replyContent;
  final String sentDate;
  final String replyDate;
  final String senderName;
  final bool isReplied;
  final bool isReadByUser;

  const FeedbackItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.subject,
    required this.content,
    required this.replyContent,
    required this.sentDate,
    required this.replyDate,
    required this.senderName,
    required this.isReplied,
    required this.isReadByUser,
  });

  factory FeedbackItem.fromJson(Map<String, dynamic> json) {
    final replyRaw = NativePhase2Parsers.stripHtml(
      NativePhase2Parsers.str(json['noi_dung_tra_loi']),
    );
    final contentRaw = NativePhase2Parsers.stripHtml(
      NativePhase2Parsers.str(json['noi_dung']),
    );
    final hasReply = NativePhase2Parsers.toBool(
      json['is_tra_loi'],
      fallback: replyRaw.isNotEmpty,
    );
    return FeedbackItem(
      id: NativePhase2Parsers.str(json['id'] ?? json['id_y_kien']),
      categoryId: NativePhase2Parsers.str(json['id_phan_loai']),
      categoryName: NativePhase2Parsers.str(
        json['ten_phan_loai'] ?? json['phan_loai'],
      ),
      subject: NativePhase2Parsers.str(json['chu_de']),
      content: contentRaw,
      replyContent: replyRaw,
      sentDate: NativePhase2Parsers.str(json['ngay_gui']),
      replyDate: NativePhase2Parsers.str(json['ngay_tra_loi']),
      senderName: NativePhase2Parsers.str(json['ten_nguoi_gui']),
      isReplied: hasReply || replyRaw.isNotEmpty,
      isReadByUser: NativePhase2Parsers.toBool(json['is_da_doc_user']),
    );
  }
}

class FeedbackBundle {
  final List<FeedbackCategory> categories;
  final List<FeedbackItem> items;

  const FeedbackBundle({
    required this.categories,
    required this.items,
  });
}

// ======================= 2. ĐK NGUYỆN VỌNG =======================

class WishlistCourseOption {
  final String maMon;
  final String tenMon;
  final String tenEg;
  final bool isCtdt;

  const WishlistCourseOption({
    required this.maMon,
    required this.tenMon,
    this.tenEg = '',
    this.isCtdt = true,
  });

  factory WishlistCourseOption.fromJson(Map<String, dynamic> json) {
    return WishlistCourseOption(
      maMon: NativePhase2Parsers.str(
        json['ma_mon'] ?? json['ma_mon_hoc'] ?? json['ma'],
      ),
      tenMon: NativePhase2Parsers.str(
        json['ten'] ?? json['ten_mon_hoc'] ?? json['ten_mon'],
      ),
      tenEg: NativePhase2Parsers.str(json['ten_eg']),
      isCtdt: NativePhase2Parsers.toBool(json['is_ctdt'], fallback: true),
    );
  }
}

class WishlistGroupOption {
  final String idToHoc;
  final String maMon;
  final String nhomTo;
  final String maNhom;
  final String toTh;
  final String label;

  const WishlistGroupOption({
    required this.idToHoc,
    required this.maMon,
    required this.nhomTo,
    required this.maNhom,
    required this.toTh,
    required this.label,
  });

  factory WishlistGroupOption.fromJson(Map<String, dynamic> json) {
    final idToHoc = NativePhase2Parsers.str(json['id_to_hoc'] ?? json['id']);
    final maMon = NativePhase2Parsers.str(json['ma_mon'] ?? json['ma_mon_hoc']);
    final nhomTo = NativePhase2Parsers.str(json['nhom_to']);
    final maNhom = NativePhase2Parsers.str(json['ma_nhom']);
    final toTh = NativePhase2Parsers.str(json['to_th']);
    final rawLabel = NativePhase2Parsers.str(json['ten'] ?? json['ten_nhom']);
    final computed = rawLabel.isNotEmpty
        ? rawLabel
        : [
            if (nhomTo.isNotEmpty) 'Nhóm $nhomTo',
            if (nhomTo.isEmpty && maNhom.isNotEmpty) 'Nhóm $maNhom',
            if (toTh.isNotEmpty) 'Tổ TH $toTh',
          ].join(' • ');
    return WishlistGroupOption(
      idToHoc: idToHoc,
      maMon: maMon,
      nhomTo: nhomTo,
      maNhom: maNhom,
      toTh: toTh,
      label: computed.isNotEmpty ? computed : idToHoc,
    );
  }
}

class WishlistRegisteredItem {
  final String id;
  final String hocKy;
  final String maMon;
  final String tenMon;
  final String nhomTo;
  final String lyDo;
  final String ngayYeuCau;
  final String trangThai;
  final bool canDelete;

  const WishlistRegisteredItem({
    required this.id,
    required this.hocKy,
    required this.maMon,
    required this.tenMon,
    required this.nhomTo,
    required this.lyDo,
    required this.ngayYeuCau,
    required this.trangThai,
    required this.canDelete,
  });

  factory WishlistRegisteredItem.fromJson(Map<String, dynamic> json) {
    final nhom = NativePhase2Parsers.str(json['nhom_to']);
    final maNhom = NativePhase2Parsers.str(json['ma_nhom']);
    final toTh = NativePhase2Parsers.str(json['to_th']);
    final resolvedGroup = nhom.isNotEmpty
        ? nhom
        : [
            if (maNhom.isNotEmpty) maNhom,
            if (toTh.isNotEmpty) 'TH $toTh',
          ].join(' - ');

    return WishlistRegisteredItem(
      id: NativePhase2Parsers.str(json['id_mon_nguyen_vong'] ?? json['id']),
      hocKy: NativePhase2Parsers.str(json['hoc_ky']),
      maMon: NativePhase2Parsers.str(json['ma_mon_hoc'] ?? json['ma_mon']),
      tenMon: NativePhase2Parsers.str(json['ten_mon_hoc'] ?? json['ten_mon']),
      nhomTo: resolvedGroup,
      lyDo: NativePhase2Parsers.str(json['ly_do']),
      ngayYeuCau: NativePhase2Parsers.str(json['ngay_yeu_cau']),
      trangThai: NativePhase2Parsers.str(
        json['ten_trang_thai_xl'] ?? json['trang_thai_xl'],
      ),
      canDelete: NativePhase2Parsers.toBool(json['is_cho_phep_xoa']),
    );
  }
}

class WishlistBundle {
  final bool isOpen;
  final bool mustPickGroup;
  final bool checkCurriculum;
  final List<WishlistCourseOption> courses;
  final List<WishlistGroupOption> groups;
  final List<WishlistRegisteredItem> registered;
  final String noticeMessage;

  const WishlistBundle({
    required this.isOpen,
    required this.mustPickGroup,
    required this.checkCurriculum,
    required this.courses,
    required this.groups,
    required this.registered,
    this.noticeMessage = '',
  });
}

// ======================= 3. RÚT MÔN HỌC =======================

class WithdrawableCourseItem {
  final String idKqdk;
  final String idToHoc;
  final String idMon;
  final String maMon;
  final String tenMon;
  final String nhomTo;
  final double soTinChi;
  final String lop;
  final String ngayDangKy;
  final String trangThai;
  final bool isWithdrawn;
  final bool enableDelete;
  final double soTienNo;

  const WithdrawableCourseItem({
    required this.idKqdk,
    required this.idToHoc,
    required this.idMon,
    required this.maMon,
    required this.tenMon,
    required this.nhomTo,
    required this.soTinChi,
    required this.lop,
    required this.ngayDangKy,
    required this.trangThai,
    required this.isWithdrawn,
    required this.enableDelete,
    required this.soTienNo,
  });

  factory WithdrawableCourseItem.fromJson(Map<String, dynamic> json) {
    final toHoc = NativePhase2Parsers.toMap(json['to_hoc']);
    final idToHoc = NativePhase2Parsers.str(
      toHoc['id_to_hoc'] ?? json['id_to_hoc'],
    );
    final idMon = NativePhase2Parsers.str(
      toHoc['id_mon'] ?? json['id_mon'] ?? toHoc['ma_mon'] ?? json['ma_mon'],
    );
    final maMon = NativePhase2Parsers.str(toHoc['ma_mon'] ?? json['ma_mon']);
    final tenMon = NativePhase2Parsers.str(
      toHoc['ten_mon'] ?? json['ten_mon'] ?? json['ten_mon_hoc'],
    );
    final nhomTo = NativePhase2Parsers.str(toHoc['nhom_to'] ?? json['nhom_to']);
    final soTc = NativePhase2Parsers.toDouble(
      toHoc['so_tc'] ??
          toHoc['so_tin_chi'] ??
          json['so_tc'] ??
          json['so_tin_chi'],
    );
    final lop = NativePhase2Parsers.str(
      json['ma_lop_hien_thi'] ??
          json['lop_ds'] ??
          toHoc['lop'] ??
          json['ten_lop'],
    );

    return WithdrawableCourseItem(
      idKqdk: NativePhase2Parsers.str(json['id_kqdk'] ?? json['id']),
      idToHoc: idToHoc,
      idMon: idMon,
      maMon: maMon,
      tenMon: tenMon,
      nhomTo: nhomTo,
      soTinChi: soTc,
      lop: lop,
      ngayDangKy: NativePhase2Parsers.str(json['ngay_dang_ky']),
      trangThai: NativePhase2Parsers.str(json['trang_thai_mon']),
      isWithdrawn: NativePhase2Parsers.toBool(json['is_da_rut_mon_hoc']),
      enableDelete: NativePhase2Parsers.toBool(json['enable_xoa']),
      soTienNo: NativePhase2Parsers.toDouble(json['so_tien_no']),
    );
  }
}

class WithdrawalBundle {
  final double minCredits;
  final bool requireEmailOtp;
  final List<WithdrawableCourseItem> items;
  final String serverMessage;
  final bool isPeriodClosed;

  const WithdrawalBundle({
    required this.minCredits,
    required this.requireEmailOtp,
    required this.items,
    this.serverMessage = '',
    this.isPeriodClosed = false,
  });

  List<WithdrawableCourseItem> get activeItems =>
      items.where((e) => !e.isWithdrawn).toList();

  double get totalActiveCredits =>
      activeItems.fold<double>(0, (sum, e) => sum + e.soTinChi);
}
