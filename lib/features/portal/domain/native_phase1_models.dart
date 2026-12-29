Map<String, dynamic> _asMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry('$k', v));
  }
  return const {};
}

List<dynamic> _asList(dynamic raw) => raw is List ? raw : const [];

String _asStr(dynamic raw) => (raw ?? '').toString().trim();

int _asInt(dynamic raw, [int fallback = 0]) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse(_asStr(raw)) ?? fallback;
}

bool _asBool(dynamic raw) {
  if (raw is bool) return raw;
  final s = _asStr(raw).toLowerCase();
  return s == 'true' || s == '1';
}

// ============================================================================
// 1. THỜI KHÓA BIỂU DẠNG HỌC KỲ (/api/sch/w-locdstkbhockytheodoituong)
// ============================================================================

class SemesterScheduleEntry {
  final String idToHoc;
  final String maMon;
  final String tenMon;
  final String soTc;
  final String nhomTo;
  final int soTietLt;
  final int soTietTh;
  final String tenLop;
  final String tkb;
  final String tooltip;
  final int thu;
  final int tbd;
  final int soTiet;
  final String tuGio;
  final String denGio;
  final String phong;
  final String gv;
  final String dtGv;
  final String gcToHoc;
  final String linkHocOnline;
  final bool isDayBu;
  final String dayPhongHk;
  final String diaChiCoSo;

  const SemesterScheduleEntry({
    required this.idToHoc,
    required this.maMon,
    required this.tenMon,
    required this.soTc,
    required this.nhomTo,
    required this.soTietLt,
    required this.soTietTh,
    required this.tenLop,
    required this.tkb,
    required this.tooltip,
    required this.thu,
    required this.tbd,
    required this.soTiet,
    required this.tuGio,
    required this.denGio,
    required this.phong,
    required this.gv,
    required this.dtGv,
    required this.gcToHoc,
    required this.linkHocOnline,
    required this.isDayBu,
    required this.dayPhongHk,
    required this.diaChiCoSo,
  });

  factory SemesterScheduleEntry.fromJson(Map<String, dynamic> j) {
    return SemesterScheduleEntry(
      idToHoc: _asStr(j['id_to_hoc']),
      maMon: _asStr(j['ma_mon']),
      tenMon: _asStr(j['ten_mon']),
      soTc: _asStr(j['so_tc']),
      nhomTo: _asStr(j['nhom_to']),
      soTietLt: _asInt(j['so_tiet_lt']),
      soTietTh: _asInt(j['so_tiet_th']),
      tenLop: _asStr(j['ten_lop']),
      tkb: _asStr(j['tkb']),
      tooltip: _asStr(j['tooltip']),
      thu: _asInt(j['thu']),
      tbd: _asInt(j['tbd']),
      soTiet: _asInt(j['so_tiet']),
      tuGio: _asStr(j['tu_gio']),
      denGio: _asStr(j['den_gio']),
      phong: _asStr(j['phong']),
      gv: _asStr(j['gv']),
      dtGv: _asStr(j['dt_gv']),
      gcToHoc: _asStr(j['gc_to_hoc']),
      linkHocOnline: _asStr(j['link_hoc_online']),
      isDayBu: _asBool(j['is_day_bu']),
      dayPhongHk: _asStr(j['day_phong_hk']),
      diaChiCoSo: _asStr(j['dia_chi_co_so']),
    );
  }

  String get dayLabel {
    if (thu == 8) return 'Chủ Nhật';
    if (thu >= 2 && thu <= 7) return 'Thứ $thu';
    return 'Chưa xếp thứ';
  }

  int get daySortOrder => (thu >= 2 && thu <= 8) ? thu : 99;

  String get periodLabel {
    if (tbd <= 0) return '';
    if (soTiet <= 1) return 'Tiết $tbd';
    return 'Tiết $tbd - ${tbd + soTiet - 1}';
  }

  String get timeLabel {
    if (tuGio.isNotEmpty && denGio.isNotEmpty) return '$tuGio - $denGio';
    return tuGio.isNotEmpty ? tuGio : denGio;
  }

  String get roomDisplay {
    if (phong.isEmpty) return dayPhongHk;
    if (dayPhongHk.isEmpty || dayPhongHk.toLowerCase() == phong.toLowerCase()) {
      return phong;
    }
    return '$phong ($dayPhongHk)';
  }

  double get creditsNum => double.tryParse(soTc.replaceAll(',', '.')) ?? 0;

  String get groupKey =>
      idToHoc.isNotEmpty ? idToHoc : '$maMon|$nhomTo|$tenLop';
}

class SemesterScheduleGroup {
  final String groupKey;
  final String maMon;
  final String tenMon;
  final String soTc;
  final String nhomTo;
  final String tenLop;
  final int soTietLt;
  final int soTietTh;
  final List<SemesterScheduleEntry> entries;

  const SemesterScheduleGroup({
    required this.groupKey,
    required this.maMon,
    required this.tenMon,
    required this.soTc,
    required this.nhomTo,
    required this.tenLop,
    required this.soTietLt,
    required this.soTietTh,
    required this.entries,
  });

  double get creditsNum => double.tryParse(soTc.replaceAll(',', '.')) ?? 0;
}

class SemesterScheduleResponse {
  final List<SemesterScheduleEntry> entries;
  final String thongBao;
  final int totalItems;

  const SemesterScheduleResponse({
    required this.entries,
    this.thongBao = '',
    this.totalItems = 0,
  });

  factory SemesterScheduleResponse.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    final rawList = _asList(data['ds_nhom_to']);
    final items = rawList
        .map((e) => SemesterScheduleEntry.fromJson(_asMap(e)))
        .where((e) => e.tenMon.isNotEmpty || e.maMon.isNotEmpty)
        .toList();

    return SemesterScheduleResponse(
      entries: items,
      thongBao: _asStr(data['thong_bao']).isNotEmpty
          ? _asStr(data['thong_bao'])
          : _asStr(root['message']),
      totalItems: _asInt(data['total_items'], items.length),
    );
  }

  List<SemesterScheduleGroup> get groups {
    final map = <String, List<SemesterScheduleEntry>>{};
    for (final e in entries) {
      map.putIfAbsent(e.groupKey, () => <SemesterScheduleEntry>[]).add(e);
    }
    return [
      for (final entry in map.entries)
        SemesterScheduleGroup(
          groupKey: entry.key,
          maMon: entry.value.first.maMon,
          tenMon: entry.value.first.tenMon,
          soTc: entry.value.first.soTc,
          nhomTo: entry.value.first.nhomTo,
          tenLop: entry.value.first.tenLop,
          soTietLt: entry.value.first.soTietLt,
          soTietTh: entry.value.first.soTietTh,
          entries: entry.value,
        ),
    ];
  }

  double get totalCredits {
    double sum = 0;
    for (final g in groups) {
      sum += g.creditsNum;
    }
    return sum;
  }
}

// ============================================================================
// 2. MÔN HỌC TIÊN QUYẾT (/api/rms/w-locdsloaitienquyet + w-locdsmontienquyet)
// ============================================================================

class PrerequisiteTypeOption {
  final int value;
  final String label;
  final String labelEn;
  final bool isDefault;

  const PrerequisiteTypeOption({
    required this.value,
    required this.label,
    this.labelEn = '',
    this.isDefault = false,
  });

  factory PrerequisiteTypeOption.fromJson(Map<String, dynamic> j) {
    return PrerequisiteTypeOption(
      value: _asInt(j['gia_tri']),
      label: _asStr(j['mieu_ta']),
      labelEn: _asStr(j['mieu_ta_eg']),
      isDefault: _asBool(j['is_mac_dinh']),
    );
  }

  static const List<PrerequisiteTypeOption> fallbackDefaults = [
    PrerequisiteTypeOption(
      value: 1,
      label: 'Tiên quyết',
      labelEn: 'Prerequisite',
    ),
    PrerequisiteTypeOption(
      value: 2,
      label: 'Học trước',
      labelEn: 'Study in advance',
    ),
    PrerequisiteTypeOption(
      value: 3,
      label: 'Song hành',
      labelEn: 'Co-requisite',
    ),
  ];
}

class PrerequisiteCourseItem {
  final String registerCode;
  final String registerName;
  final String requiredCode;
  final String requiredName;
  final String block;

  const PrerequisiteCourseItem({
    required this.registerCode,
    required this.registerName,
    required this.requiredCode,
    required this.requiredName,
    this.block = '',
  });

  factory PrerequisiteCourseItem.fromJson(Map<String, dynamic> j) {
    final rawBlock = _asStr(j['khoi']);
    final cleanBlock = RegExp(r'^_+$').hasMatch(rawBlock) ? '' : rawBlock;
    return PrerequisiteCourseItem(
      registerCode: _asStr(j['ma_mon_dang_ky']),
      registerName: _asStr(j['ten_mon_dang_ky']),
      requiredCode: _asStr(j['ma_mon_yeu_cau']),
      requiredName: _asStr(j['ten_mon_yeu_cau']),
      block: cleanBlock,
    );
  }
}

class PrerequisiteTabBundle {
  final PrerequisiteTypeOption type;
  final List<PrerequisiteCourseItem> items;

  const PrerequisiteTabBundle({
    required this.type,
    required this.items,
  });
}

// ============================================================================
// 3. KẾT QUẢ XÉT TỐT NGHIỆP (/api/srm/w-xemkqtotnghiepsinhvien)
// ============================================================================

class GraduationInfoRow {
  final String label;
  final String value;

  const GraduationInfoRow({
    required this.label,
    required this.value,
  });
}

class GraduationRecord {
  final List<GraduationInfoRow> fields;

  const GraduationRecord({required this.fields});

  bool get isNotEmpty => fields.isNotEmpty;
}

class GraduationReviewResponse {
  final bool isPassed;
  final String message;
  final int totalItems;
  final List<GraduationInfoRow> summaryRows;
  final List<GraduationRecord> submittedDocs;
  final List<GraduationRecord> detailRows;

  const GraduationReviewResponse({
    required this.isPassed,
    required this.message,
    this.totalItems = 0,
    this.summaryRows = const [],
    this.submittedDocs = const [],
    this.detailRows = const [],
  });

  static const Map<String, String> _knownFieldLabels = {
    'ten_dot_xet': 'Đợt xét tốt nghiệp',
    'dot_xet': 'Đợt xét',
    'ngay_xet': 'Ngày xét',
    'xep_loai_tn': 'Xếp loại tốt nghiệp',
    'xep_loai': 'Xếp loại',
    'diem_tb_tich_luy': 'Điểm TB tích lũy',
    'diem_tich_luy': 'Điểm tích lũy',
    'diem_tb': 'Điểm trung bình',
    'so_tc_tich_luy': 'Tín chỉ tích lũy',
    'tong_tin_chi': 'Tổng tín chỉ',
    'so_tc_yeu_cau': 'Tín chỉ yêu cầu',
    'so_quyet_dinh': 'Số quyết định',
    'quyet_dinh': 'Quyết định',
    'ly_do': 'Lý do',
    'ghi_chu': 'Ghi chú',
  };

  static GraduationRecord _parseRecord(Map<String, dynamic> m) {
    final fields = <GraduationInfoRow>[];
    for (final entry in m.entries) {
      final k = entry.key;
      if (k.startsWith('id_') || k.endsWith('_eg') || k == 'id') continue;
      final v = entry.value;
      if (v == null || v is Map || v is List) continue;
      final s = v is bool ? (v ? 'Có' : 'Không') : _asStr(v);
      if (s.isNotEmpty) {
        fields.add(
          GraduationInfoRow(label: k.replaceAll('_', ' '), value: s),
        );
      }
    }
    return GraduationRecord(fields: fields);
  }

  factory GraduationReviewResponse.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    final isPassed = _asBool(data['is_dat']);
    final msg = _asStr(data['thong_bao']).isNotEmpty
        ? _asStr(data['thong_bao'])
        : _asStr(root['message']);

    final summary = <GraduationInfoRow>[];
    for (final entry in _knownFieldLabels.entries) {
      final val = _asStr(data[entry.key]);
      if (val.isNotEmpty) {
        summary.add(GraduationInfoRow(label: entry.value, value: val));
      }
    }

    final docs = _asList(data['ds_ho_so_sinh_vien_da_nop'])
        .map((e) => _parseRecord(_asMap(e)))
        .where((r) => r.isNotEmpty)
        .toList();

    final details = <GraduationRecord>[];
    for (final entry in data.entries) {
      if (entry.key == 'ds_ho_so_sinh_vien_da_nop') continue;
      if (entry.value is List) {
        for (final item in entry.value as List) {
          final parsed = _parseRecord(_asMap(item));
          if (parsed.isNotEmpty) details.add(parsed);
        }
      }
    }

    return GraduationReviewResponse(
      isPassed: isPassed,
      message: msg,
      totalItems: _asInt(data['total_items'], details.length),
      summaryRows: summary,
      submittedDocs: docs,
      detailRows: details,
    );
  }
}
