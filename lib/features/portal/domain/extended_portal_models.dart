import 'dart:convert';
import 'dart:typed_data';
import 'package:tnut_student_app/core/config/tnut_config.dart';

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return {};
}

List<dynamic> _asList(dynamic value) => value is List ? value : const [];

String _asStr(dynamic value) => value == null ? '' : value.toString();

String _asTrimmed(dynamic value) => _asStr(value).trim();

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(_asTrimmed(value)) ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  final normalized = _asTrimmed(value).replaceAll(',', '.');
  return double.tryParse(normalized) ?? fallback;
}

bool _asBool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  final normalized = _asTrimmed(value).toLowerCase();
  return normalized == 'true' ||
      normalized == '1' ||
      normalized == 'x' ||
      normalized == 'yes';
}

DateTime? _parseIsoDate(dynamic value) {
  final raw = _asTrimmed(value);
  if (raw.isEmpty) {
    return null;
  }
  return DateTime.tryParse(raw);
}

/// Parse định dạng "dd/MM/yyyy HH:mm:ss" trong API Điểm danh.
DateTime? _parseDmyHms(dynamic value) {
  final raw = _asTrimmed(value);
  if (raw.isEmpty) {
    return null;
  }
  final match = RegExp(
    r'^(\d{1,2})/(\d{1,2})/(\d{4})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$',
  ).firstMatch(raw);
  if (match == null) {
    return DateTime.tryParse(raw);
  }
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final year = int.parse(match.group(3)!);
  final hour = int.tryParse(match.group(4) ?? '0') ?? 0;
  final minute = int.tryParse(match.group(5) ?? '0') ?? 0;
  final second = int.tryParse(match.group(6) ?? '0') ?? 0;
  return DateTime(year, month, day, hour, minute, second);
}

String _decodeHtmlEntities(String input) {
  var result = input
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ');
  result = result.replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
    final code = int.tryParse(match.group(1) ?? '');
    return code == null ? match.group(0)! : String.fromCharCode(code);
  });
  return result;
}

String _stripHtml(String html) {
  if (html.isEmpty) {
    return '';
  }
  var text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<hr\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</div\s*>', caseSensitive: false), '\n')
      .replaceAll(
          RegExp(r'<figure[^>]*>.*?</figure>',
              caseSensitive: false, dotAll: true),
          '\n')
      .replaceAll(RegExp(r'<img[^>]*>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  text = _decodeHtmlEntities(text);
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return text.trim();
}

// ---------------------------------------------------------------------------
// 1. PHIẾU BÁO & NỘP HỌC PHÍ (EDUBILL)
// ---------------------------------------------------------------------------

class EduBillSlip {
  final String id;
  final String title;
  final double amount;
  final String status;
  final String dueDate;
  final Map<String, dynamic> raw;

  const EduBillSlip({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
    this.raw = const {},
  });

  factory EduBillSlip.fromJson(Map<String, dynamic> json) {
    final id = _asTrimmed(
      json['id_phieu_bao'] ?? json['id'] ?? json['ma_phieu'],
    );
    final title = _asTrimmed(
      json['ten_khoan_thu'] ??
          json['noi_dung'] ??
          json['tieu_de'] ??
          json['dien_giai'] ??
          'Phiếu báo học phí',
    );
    final amount = _asDouble(
      json['so_tien'] ??
          json['so_tien_phai_dong'] ??
          json['con_no'] ??
          json['tong_tien'],
    );
    final status = _asTrimmed(
      json['trang_thai'] ?? json['ten_trang_thai'],
    );
    final dueDate = _asTrimmed(
      json['han_nop'] ?? json['ngay_het_han'] ?? json['ngay_tao'],
    );
    return EduBillSlip(
      id: id,
      title: title,
      amount: amount,
      status: status,
      dueDate: dueDate,
      raw: json,
    );
  }
}

class EduBillSummary {
  final String errorCode;
  final bool isPaymentOpen;
  final bool allowCustomAmount;
  final bool singleSlipOnly;
  final bool useEduBill;
  final String buttonTitle;
  final String eduBillUrl;
  final String targetSemester;
  final String idDvpc;
  final List<EduBillSlip> slips;
  final List<EduBillSlip> dormSlips;

  const EduBillSummary({
    required this.errorCode,
    required this.isPaymentOpen,
    required this.allowCustomAmount,
    required this.singleSlipOnly,
    required this.useEduBill,
    required this.buttonTitle,
    required this.eduBillUrl,
    required this.targetSemester,
    required this.idDvpc,
    required this.slips,
    required this.dormSlips,
  });

  bool get isOutsideWindow =>
      errorCode == 'NGOAI_THOI_GIAN_CHO_PHEP_DONG_HP' ||
      (!isPaymentOpen && slips.isEmpty && dormSlips.isEmpty);

  bool get canOpenEduBill => useEduBill && eduBillUrl.isNotEmpty;

  String get statusMessage {
    if (errorCode == 'NGOAI_THOI_GIAN_CHO_PHEP_DONG_HP') {
      return 'Hiện đang ngoài thời gian cho phép đóng học phí trực tuyến.';
    }
    if (errorCode.isNotEmpty) {
      return errorCode.replaceAll('_', ' ');
    }
    if (slips.isEmpty && dormSlips.isEmpty) {
      return 'Không có phiếu báo học phí cần nộp.';
    }
    return '';
  }

  factory EduBillSummary.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    return EduBillSummary(
      errorCode: _asTrimmed(data['thong_bao_loi']),
      isPaymentOpen: _asBool(data['is_thoi_gian_hp']),
      allowCustomAmount: _asBool(data['is_cho_nhap_so_tien']),
      singleSlipOnly: _asBool(data['is_chon_mot_phieu']),
      useEduBill: _asBool(data['is_dong_hp_edubill']),
      buttonTitle: _asTrimmed(data['tieu_de_button']).isEmpty
          ? 'THANH TOÁN'
          : _asTrimmed(data['tieu_de_button']),
      eduBillUrl: _asTrimmed(data['URL_EduBill']),
      targetSemester: _asTrimmed(data['setting_nhhk_thu']),
      idDvpc: _asTrimmed(data['id_dvpc']),
      slips: _asList(data['ds_phieu_bao'])
          .map((e) => EduBillSlip.fromJson(_asMap(e)))
          .toList(),
      dormSlips: _asList(data['ds_phieu_bao_ktx'])
          .map((e) => EduBillSlip.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. THÔNG BÁO & TIN TỨC
// ---------------------------------------------------------------------------

class PortalNotice {
  final String id;
  final String title;
  final String rawContent;
  final String plainText;
  final List<String> links;
  final List<Uint8List> embeddedImages;
  final String sender;
  final String audience;
  final DateTime? sentAt;
  final DateTime? readAt;
  final bool isMustRead;
  final bool isRead;
  final String feedback;
  final bool canViewFeedback;

  const PortalNotice({
    required this.id,
    required this.title,
    required this.rawContent,
    required this.plainText,
    required this.links,
    required this.embeddedImages,
    required this.sender,
    required this.audience,
    required this.sentAt,
    required this.readAt,
    required this.isMustRead,
    required this.isRead,
    required this.feedback,
    required this.canViewFeedback,
  });

  bool get hasEmbeddedImages => embeddedImages.isNotEmpty;

  static List<String> _extractLinks(String plainText) {
    final matches = RegExp(r'https?://[^\s<>")]+', caseSensitive: false)
        .allMatches(plainText);
    final seen = <String>{};
    final result = <String>[];
    for (final match in matches) {
      var url = match.group(0) ?? '';
      url = url.replaceAll(RegExp(r"[.,;']+$"), '');
      if (url.isNotEmpty && seen.add(url)) {
        result.add(url);
      }
    }
    return result;
  }

  static List<Uint8List> _extractBase64Images(String rawHtml) {
    final matches = RegExp(
      r'data:image\/[a-zA-Z0-9.+-]+;base64,([A-Za-z0-9+/=\s]+)',
      caseSensitive: false,
    ).allMatches(rawHtml);
    final images = <Uint8List>[];
    for (final match in matches) {
      final rawB64 = (match.group(1) ?? '').replaceAll(RegExp(r'\s+'), '');
      if (rawB64.isEmpty) {
        continue;
      }
      try {
        images.add(base64Decode(rawB64));
      } catch (_) {}
    }
    return images;
  }

  factory PortalNotice.fromJson(Map<String, dynamic> json) {
    final raw = _asStr(json['noi_dung']);
    final plain = _stripHtml(raw);
    return PortalNotice(
      id: _asStr(json['id']),
      title: _asTrimmed(json['tieu_de']),
      rawContent: raw,
      plainText: plain,
      links: _extractLinks(plain),
      embeddedImages: _extractBase64Images(raw),
      sender: _asTrimmed(json['nguoi_gui']),
      audience: _asTrimmed(json['doi_tuong_search']),
      sentAt: _parseIsoDate(json['ngay_gui']),
      readAt: _parseIsoDate(json['ngay_xem']),
      isMustRead: _asBool(json['is_phai_xem']),
      isRead: _asBool(json['is_da_doc']),
      feedback: _asTrimmed(json['phan_hoi']),
      canViewFeedback: _asBool(json['is_xem_phan_hoi']),
    );
  }
}

class PortalNoticeFeed {
  final int totalItems;
  final int totalPages;
  final int unreadCount;
  final List<PortalNotice> items;

  const PortalNoticeFeed({
    required this.totalItems,
    required this.totalPages,
    required this.unreadCount,
    required this.items,
  });

  factory PortalNoticeFeed.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    return PortalNoticeFeed(
      totalItems: _asInt(data['total_items']),
      totalPages: _asInt(data['total_pages'], 1),
      unreadCount: _asInt(data['notification']),
      items: _asList(data['ds_thong_bao'])
          .map((e) => PortalNotice.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. HỒ SƠ / THỐNG KÊ KẾT QUẢ HỌC TẬP (w-inketquahoctap)
// ---------------------------------------------------------------------------

class AcademicSummaryResponse {
  final int count1;
  final int count2;
  final int count3;
  final int count4;
  final double avg1;
  final double avg2;
  final double avg3;
  final String note;
  final List<Map<String, dynamic>> rawItems;

  const AcademicSummaryResponse({
    required this.count1,
    required this.count2,
    required this.count3,
    required this.count4,
    required this.avg1,
    required this.avg2,
    required this.avg3,
    required this.note,
    required this.rawItems,
  });

  factory AcademicSummaryResponse.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    return AcademicSummaryResponse(
      count1: _asInt(data['so_luong1']),
      count2: _asInt(data['so_luong2']),
      count3: _asInt(data['so_luong3']),
      count4: _asInt(data['so_luong4']),
      avg1: _asDouble(data['diem_trung_binh1']),
      avg2: _asDouble(data['diem_trung_binh2']),
      avg3: _asDouble(data['diem_trung_binh3']),
      note: _asTrimmed(data['ghi_chu_1']),
      rawItems: _asList(data['ds_du_lieu']).map(_asMap).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. CHƯƠNG TRÌNH ĐÀO TẠO
// ---------------------------------------------------------------------------

class CurriculumLessonPart {
  final String name;
  final int periods;

  const CurriculumLessonPart({
    required this.name,
    required this.periods,
  });

  factory CurriculumLessonPart.fromJson(Map<String, dynamic> json) {
    return CurriculumLessonPart(
      name: _asTrimmed(json['ten_thanh_phan']),
      periods: _asInt(json['so_tiet']),
    );
  }
}

class CurriculumMajor {
  final int majorType;
  final String code;
  final String name;

  const CurriculumMajor({
    required this.majorType,
    required this.code,
    required this.name,
  });

  factory CurriculumMajor.fromJson(Map<String, dynamic> json) {
    return CurriculumMajor(
      majorType: _asInt(json['loai_nganh']),
      code: _asTrimmed(json['ma_nganh']),
      name: _asTrimmed(json['ten_nganh']),
    );
  }
}

class CurriculumCourse {
  final String blockId;
  final String courseId;
  final String code;
  final String name;
  final String englishName;
  final double credits;
  final double tuitionCredits;
  final bool isMandatory;
  final bool isStudied;
  final bool isPassed;
  final bool isCore;
  final int theoryPeriods;
  final int practicePeriods;
  final int totalPeriods;
  final String electiveGroup;
  final String note;
  final List<CurriculumLessonPart> lessonParts;

  const CurriculumCourse({
    required this.blockId,
    required this.courseId,
    required this.code,
    required this.name,
    required this.englishName,
    required this.credits,
    required this.tuitionCredits,
    required this.isMandatory,
    required this.isStudied,
    required this.isPassed,
    required this.isCore,
    required this.theoryPeriods,
    required this.practicePeriods,
    required this.totalPeriods,
    required this.electiveGroup,
    required this.note,
    required this.lessonParts,
  });

  bool get isConfirmationRecord => code.toUpperCase() == 'PDT001';

  factory CurriculumCourse.fromJson(Map<String, dynamic> json) {
    return CurriculumCourse(
      blockId: _asStr(json['id_khoi']),
      courseId: _asStr(json['id_mon']),
      code: _asTrimmed(json['ma_mon']),
      name: _asTrimmed(json['ten_mon']),
      englishName: _asTrimmed(json['ten_mon_eg']),
      credits: _asDouble(json['so_tin_chi']),
      tuitionCredits: _asDouble(json['so_tin_chi_hp']),
      isMandatory: _asBool(json['mon_bat_buoc']),
      isStudied: _asBool(json['mon_da_hoc']),
      isPassed: _asBool(json['mon_da_dat']),
      isCore: _asBool(json['mon_cot_loi']),
      theoryPeriods: _asInt(json['ly_thuyet']),
      practicePeriods: _asInt(json['thuc_hanh']),
      totalPeriods: _asInt(json['tong_tiet']),
      electiveGroup: _asTrimmed(json['nhom_tc']),
      note: _asTrimmed(json['ghi_chu_mon_hoc']),
      lessonParts: _asList(json['ds_tiet_thanh_phan'])
          .map((e) => CurriculumLessonPart.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

class CurriculumSemester {
  final String semesterCode;
  final String semesterName;
  final List<CurriculumCourse> courses;

  const CurriculumSemester({
    required this.semesterCode,
    required this.semesterName,
    required this.courses,
  });

  List<CurriculumCourse> get realCourses =>
      courses.where((c) => !c.isConfirmationRecord).toList();

  factory CurriculumSemester.fromJson(Map<String, dynamic> json) {
    return CurriculumSemester(
      semesterCode: _asTrimmed(json['hoc_ky']),
      semesterName: _asTrimmed(json['ten_hoc_ky']),
      courses: _asList(json['ds_CTDT_mon_hoc'])
          .map((e) => CurriculumCourse.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

class CurriculumResponse {
  final int totalItems;
  final int planType;
  final bool showLessonBreakdown;
  final List<CurriculumMajor> majors;
  final List<CurriculumSemester> semesters;
  final double computedTotalCredits;
  final double computedStudiedCredits;
  final double computedPassedCredits;

  const CurriculumResponse({
    required this.totalItems,
    required this.planType,
    required this.showLessonBreakdown,
    required this.majors,
    required this.semesters,
    required this.computedTotalCredits,
    required this.computedStudiedCredits,
    required this.computedPassedCredits,
  });

  factory CurriculumResponse.fromResponse(
    Map<String, dynamic> root, {
    required int planType,
  }) {
    final data = _asMap(root['data']);
    final semesters = _asList(data['ds_CTDT_hocky'])
        .map((e) => CurriculumSemester.fromJson(_asMap(e)))
        .toList();

    final seenTotal = <String>{};
    var totalCredits = 0.0;
    var studiedCredits = 0.0;
    var passedCredits = 0.0;
    for (final semester in semesters) {
      for (final course in semester.realCourses) {
        final key = course.courseId.isNotEmpty ? course.courseId : course.code;
        if (seenTotal.add(key)) {
          totalCredits += course.credits;
          if (course.isStudied) {
            studiedCredits += course.credits;
          }
          if (course.isPassed) {
            passedCredits += course.credits;
          }
        }
      }
    }

    return CurriculumResponse(
      totalItems: _asInt(data['total_items']),
      planType: planType,
      showLessonBreakdown: _asBool(data['is_show_tiettp']),
      majors: _asList(data['ds_nganh_sinh_vien'])
          .map((e) => CurriculumMajor.fromJson(_asMap(e)))
          .toList(),
      semesters: semesters,
      computedTotalCredits: totalCredits,
      computedStudiedCredits: studiedCredits,
      computedPassedCredits: passedCredits,
    );
  }
}

// ---------------------------------------------------------------------------
// 5. KẾT QUẢ ĐĂNG KÝ HỌC PHẦN
// ---------------------------------------------------------------------------

class RegisteredCourseItem {
  final String registrationId;
  final String classGroupId;
  final String courseId;
  final String courseCode;
  final String courseName;
  final String englishName;
  final double credits;
  final String groupCode;
  final String status;
  final DateTime? registeredAt;
  final bool isWithdrawn;
  final bool canDelete;
  final String deleteReason;
  final double estimatedFee;
  final List<String> scheduleLines;
  final String examLocation;

  const RegisteredCourseItem({
    required this.registrationId,
    required this.classGroupId,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.englishName,
    required this.credits,
    required this.groupCode,
    required this.status,
    required this.registeredAt,
    required this.isWithdrawn,
    required this.canDelete,
    required this.deleteReason,
    required this.estimatedFee,
    required this.scheduleLines,
    required this.examLocation,
  });

  bool get isConfirmationRecord =>
      courseCode.toUpperCase() == 'PDT001' ||
      groupCode.toUpperCase() == 'XNDKMH';

  factory RegisteredCourseItem.fromJson(Map<String, dynamic> json) {
    final toHoc = _asMap(json['to_hoc']);
    // Ưu tiên so_tc (String) vì so_tc_so trong API TNUT luôn trả 0.0.
    final soTcRaw = _asTrimmed(toHoc['so_tc']);
    final credits =
        soTcRaw.isNotEmpty ? _asDouble(soTcRaw) : _asDouble(toHoc['so_tc_so']);

    final rawTkb = _asStr(toHoc['tkb']);
    final lines = rawTkb
        .split(RegExp(r'<hr\s*/?>', caseSensitive: false))
        .map((line) => _stripHtml(line).trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return RegisteredCourseItem(
      registrationId: _asStr(json['id_kqdk']),
      classGroupId: _asStr(toHoc['id_to_hoc']),
      courseId: _asStr(toHoc['id_mon']),
      courseCode: _asTrimmed(toHoc['ma_mon']),
      courseName: _asTrimmed(toHoc['ten_mon']),
      englishName: _asTrimmed(toHoc['ten_mon_eg']),
      credits: credits,
      groupCode: _asTrimmed(toHoc['nhom_to']),
      status: _asTrimmed(json['trang_thai_mon']),
      registeredAt: _parseIsoDate(json['ngay_dang_ky']),
      isWithdrawn: _asBool(json['is_da_rut_mon_hoc']),
      canDelete: _asBool(json['enable_xoa']),
      deleteReason: _asTrimmed(json['dien_giai_enable_xoa']),
      estimatedFee: _asDouble(json['hoc_phi_tam_tinh']),
      scheduleLines: lines,
      examLocation: _asTrimmed(json['ten_dia_diem_thi']),
    );
  }
}

class RegistrationResultResponse {
  final int totalItems;
  final int minCredits;
  final DateTime? printedAt;
  final bool isConfirmed;
  final bool sendWithdrawEmail;
  final List<RegisteredCourseItem> items;

  const RegistrationResultResponse({
    required this.totalItems,
    required this.minCredits,
    required this.printedAt,
    required this.isConfirmed,
    required this.sendWithdrawEmail,
    required this.items,
  });

  List<RegisteredCourseItem> get realCourses =>
      items.where((item) => !item.isConfirmationRecord).toList();

  double get totalCredits =>
      realCourses.fold(0.0, (sum, item) => sum + item.credits);

  factory RegistrationResultResponse.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    return RegistrationResultResponse(
      totalItems: _asInt(data['total_items']),
      minCredits: _asInt(data['so_tin_chi_min']),
      printedAt: _parseIsoDate(data['ngay_in']),
      isConfirmed: _asBool(data['is_xac_nhan_kqdk']),
      sendWithdrawEmail: _asBool(data['is_gui_mail_rut_mh']),
      items: _asList(data['ds_kqdkmh'])
          .map((e) => RegisteredCourseItem.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. KHẢO SÁT & HỌC KỲ ĐÁNH GIÁ
// ---------------------------------------------------------------------------

class SurveySemesterItem {
  final int semesterCode;
  final String semesterName;

  const SurveySemesterItem({
    required this.semesterCode,
    required this.semesterName,
  });

  factory SurveySemesterItem.fromJson(Map<String, dynamic> json) {
    return SurveySemesterItem(
      semesterCode: _asInt(json['hoc_ky']),
      semesterName: _asTrimmed(json['ten_hoc_ky']).isEmpty
          ? _asTrimmed(json['hoc_ky'])
          : _asTrimmed(json['ten_hoc_ky']),
    );
  }
}

class SurveyFormItem {
  final String code;
  final String title;
  final String status;
  final Map<String, dynamic> raw;

  const SurveyFormItem({
    required this.code,
    required this.title,
    required this.status,
    this.raw = const {},
  });

  factory SurveyFormItem.fromJson(Map<String, dynamic> json) {
    return SurveyFormItem(
      code: _asTrimmed(json['ma_form_danh_gia'] ?? json['id']),
      title: _asTrimmed(
        json['ten_form_danh_gia'] ?? json['tieu_de'] ?? 'Phiếu khảo sát',
      ),
      status: _asTrimmed(json['trang_thai'] ?? json['ten_trang_thai']),
      raw: json,
    );
  }
}

class SurveyFormResponse {
  final bool outOfWindow;
  final int code;
  final String message;
  final List<SurveyFormItem> items;

  const SurveyFormResponse({
    required this.outOfWindow,
    required this.code,
    required this.message,
    required this.items,
  });

  factory SurveyFormResponse.fromResponse(Map<String, dynamic> root) {
    final code = _asInt(root['code']);
    final ok = root['result'] == true && code != 404;
    final message = _asTrimmed(root['message']);
    if (!ok) {
      return SurveyFormResponse(
        outOfWindow: true,
        code: code,
        message: message.isEmpty
            ? 'Hiện tại ngoài thời gian thực hiện khảo sát.'
            : message,
        items: const [],
      );
    }
    final data = root['data'];
    final list = data is List
        ? data
        : _asList(
            _asMap(data)['ds_form_danh_gia'] ??
                _asMap(data)['ds_form'] ??
                _asMap(data)['ds_du_lieu'],
          );
    return SurveyFormResponse(
      outOfWindow: false,
      code: code,
      message: message,
      items: list.map((e) => SurveyFormItem.fromJson(_asMap(e))).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. ĐIỂM DANH
// ---------------------------------------------------------------------------

class AttendanceSession {
  final DateTime? studyDate;
  final DateTime? checkedAt;
  final String checkedAtText;
  final String courseCode;
  final String courseName;
  final String englishName;
  final String room;
  final int startPeriod;
  final int periodCount;
  final int statusCode;
  final String lecturerId;
  final String lecturerCode;
  final String lecturerName;
  final String lecturerPhone;
  final String lecturerEmail;
  final String lessonContent;
  final int semesterCode;
  final int totalCoursePeriods;
  final int attendedPeriods;
  final double attendanceRate;

  const AttendanceSession({
    required this.studyDate,
    required this.checkedAt,
    required this.checkedAtText,
    required this.courseCode,
    required this.courseName,
    required this.englishName,
    required this.room,
    required this.startPeriod,
    required this.periodCount,
    required this.statusCode,
    required this.lecturerId,
    required this.lecturerCode,
    required this.lecturerName,
    required this.lecturerPhone,
    required this.lecturerEmail,
    required this.lessonContent,
    required this.semesterCode,
    required this.totalCoursePeriods,
    required this.attendedPeriods,
    required this.attendanceRate,
  });

  bool get isPresent => statusCode == TnutConfig.attendancePresentStatusCode;

  factory AttendanceSession.fromJson(Map<String, dynamic> json) {
    final total = _asInt(json['tong_tiet_mon']);
    final attended = _asInt(json['tong_tiet_di_hoc_mon']);
    final rawRate = _asTrimmed(json['ti_le_hoc_mon']);
    final rate = rawRate.isNotEmpty
        ? _asDouble(rawRate)
        : (total > 0 ? (attended / total) * 100.0 : 0.0);

    return AttendanceSession(
      studyDate: _parseIsoDate(json['ngayHoc']),
      checkedAt: _parseDmyHms(json['thoi_gian_diem_danh']),
      checkedAtText: _asTrimmed(json['thoi_gian_diem_danh']),
      courseCode: _asTrimmed(json['maHocPhan']),
      courseName: _asTrimmed(json['tenHocPhan']),
      englishName: _asTrimmed(json['tenHocPhan_eg']),
      room: _asTrimmed(json['phong']),
      startPeriod: _asInt(json['tietBD']),
      periodCount: _asInt(json['soTiet']),
      statusCode: _asInt(json['trangThaiDiemDanh']),
      lecturerId: _asStr(json['idGiangVien']),
      lecturerCode: _asTrimmed(json['maGiangVien']),
      lecturerName: _asTrimmed(json['tenGiangVien']),
      lecturerPhone: _asTrimmed(json['SDT']),
      lecturerEmail: _asTrimmed(json['email']),
      lessonContent: _asTrimmed(json['NoiDungGD']),
      semesterCode: _asInt(json['nhhk']),
      totalCoursePeriods: total,
      attendedPeriods: attended,
      attendanceRate: rate,
    );
  }
}

class AttendanceCourseSummary {
  final String courseCode;
  final String courseName;
  final String lecturerName;
  final String lecturerPhone;
  final String lecturerEmail;
  final int totalCoursePeriods;
  final int attendedPeriods;
  final double attendanceRate;
  final List<AttendanceSession> sessions;

  const AttendanceCourseSummary({
    required this.courseCode,
    required this.courseName,
    required this.lecturerName,
    required this.lecturerPhone,
    required this.lecturerEmail,
    required this.totalCoursePeriods,
    required this.attendedPeriods,
    required this.attendanceRate,
    required this.sessions,
  });
}

class AttendanceResponse {
  final List<String> hiddenFields;
  final bool showAttendanceDate;
  final List<AttendanceSession> sessions;
  final List<AttendanceCourseSummary> byCourse;

  const AttendanceResponse({
    required this.hiddenFields,
    required this.showAttendanceDate,
    required this.sessions,
    required this.byCourse,
  });

  factory AttendanceResponse.fromResponse(Map<String, dynamic> root) {
    final sessions = _asList(root['data'])
        .map((e) => AttendanceSession.fromJson(_asMap(e)))
        .toList();

    final grouped = <String, List<AttendanceSession>>{};
    for (final s in sessions) {
      final key = s.courseCode.isNotEmpty ? s.courseCode : s.courseName;
      grouped.putIfAbsent(key, () => []).add(s);
    }

    final summaries = grouped.entries.map((entry) {
      final items = entry.value;
      final first = items.first;
      return AttendanceCourseSummary(
        courseCode: first.courseCode,
        courseName: first.courseName,
        lecturerName: first.lecturerName,
        lecturerPhone: first.lecturerPhone,
        lecturerEmail: first.lecturerEmail,
        totalCoursePeriods: first.totalCoursePeriods,
        attendedPeriods: first.attendedPeriods,
        attendanceRate: first.attendanceRate,
        sessions: items,
      );
    }).toList();

    return AttendanceResponse(
      hiddenFields:
          _asList(root['ds_field_an']).map((e) => _asTrimmed(e)).toList(),
      showAttendanceDate: _asBool(root['is_show_ngay_diem_danh']),
      sessions: sessions,
      byCourse: summaries,
    );
  }
}

// ---------------------------------------------------------------------------
// 8. ĐIỂM RÈN LUYỆN / NGOẠI KHÓA (ngoaikhoaadmin.tnut.edu.vn)
// ---------------------------------------------------------------------------

class ExternalTrainingItem {
  final String id;
  final String title;
  final String summary;
  final String url;
  final String createdAt;
  final Map<String, dynamic> raw;

  const ExternalTrainingItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.url,
    required this.createdAt,
    this.raw = const {},
  });

  factory ExternalTrainingItem.fromJson(Map<String, dynamic> json) {
    return ExternalTrainingItem(
      id: _asStr(json['id'] ?? json['Id']),
      title: _asTrimmed(
        json['title'] ??
            json['Title'] ??
            json['name'] ??
            json['Name'] ??
            json['ten'] ??
            'Trang hoạt động',
      ),
      summary: _stripHtml(
        _asStr(
          json['description'] ??
              json['Description'] ??
              json['content'] ??
              json['Content'] ??
              json['summary'] ??
              json['noiDung'] ??
              '',
        ),
      ),
      url: _asTrimmed(
        json['url'] ??
            json['Url'] ??
            json['link'] ??
            json['Link'] ??
            json['slug'] ??
            '',
      ),
      createdAt: _asTrimmed(
        json['createdDate'] ??
            json['CreatedDate'] ??
            json['ngayTao'] ??
            json['updatedDate'] ??
            '',
      ),
      raw: json,
    );
  }

  static List<ExternalTrainingItem> listFromDynamic(dynamic root) {
    List<dynamic> list;
    if (root is List) {
      list = root;
    } else {
      final map = _asMap(root);
      final data = map['data'] ??
          map['Data'] ??
          map['items'] ??
          map['Items'] ??
          map['result'] ??
          map['records'];
      list = data is List ? data : _asList(_asMap(data)['items']);
    }
    return list.map((e) => ExternalTrainingItem.fromJson(_asMap(e))).toList();
  }
}
// ---------------------------------------------------------------------------
// HỒ SƠ SINH VIÊN (w-locsinhvieninfo)
// ---------------------------------------------------------------------------

class StudentProfileInfo {
  final String studentId;
  final String fullName;
  final String gender;
  final String dateOfBirth;
  final String placeOfBirth;
  final String ethnicity;
  final String religion;
  final String idCard;
  final String phone;
  final String email;
  final String personalEmail;
  final String address;
  final String className;
  final String major;
  final String specialization;
  final String faculty;
  final String educationSystem;
  final String academicYear;
  final String status;
  final String advisor;

  const StudentProfileInfo({
    this.studentId = '',
    this.fullName = '',
    this.gender = '',
    this.dateOfBirth = '',
    this.placeOfBirth = '',
    this.ethnicity = '',
    this.religion = '',
    this.idCard = '',
    this.phone = '',
    this.email = '',
    this.personalEmail = '',
    this.address = '',
    this.className = '',
    this.major = '',
    this.specialization = '',
    this.faculty = '',
    this.educationSystem = '',
    this.academicYear = '',
    this.status = '',
    this.advisor = '',
  });

  bool get isEmpty =>
      studentId.isEmpty &&
      fullName.isEmpty &&
      className.isEmpty &&
      major.isEmpty &&
      faculty.isEmpty;

  factory StudentProfileInfo.fromResponse(Map<String, dynamic> root) {
    final rawData = root['data'];
    Map<String, dynamic> data;
    if (rawData is List && rawData.isNotEmpty) {
      data = _asMap(rawData.first);
    } else {
      data = _asMap(rawData);
    }
    if (data.isEmpty) {
      data = root;
    }

    String pick(List<String> keys) {
      for (final key in keys) {
        final v = _asTrimmed(data[key]);
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final addressParts = <String>[
      pick(['ho_khau_thuong_tru_gd', 'dia_chi', 'cho_o_hien_nay']),
      pick(['ho_khau_quan_huyen']),
      pick(['ho_khau_tinh_thanh']),
    ].where((e) => e.isNotEmpty).toList();

    return StudentProfileInfo(
      studentId: pick(['ma_sv', 'ma_sinh_vien', 'mssv']),
      fullName: pick(['ten_day_du', 'ho_ten', 'ten_sv', 'name']),
      gender: pick(['gioi_tinh']),
      dateOfBirth: pick(['ngay_sinh']),
      placeOfBirth: pick(['noi_sinh']),
      ethnicity: pick(['dan_toc']),
      religion: pick(['ton_giao']),
      idCard: pick(['so_cmnd', 'cccd', 'cmnd']),
      phone: pick(['dien_thoai', 'so_dien_thoai', 'dien_thoai_sv']),
      email: pick(['email', 'email1']),
      personalEmail: pick(['email2', 'email_ca_nhan']),
      address: addressParts.join(', '),
      className: pick(['lop', 'ten_lop', 'ma_lop']),
      major: pick(['nganh', 'ten_nganh']),
      specialization: pick(['chuyen_nganh', 'ten_chuyen_nganh']),
      faculty: pick(['khoa', 'ten_khoa']),
      educationSystem: pick([
        'bac_he_dao_tao',
        'he_dao_tao',
        'ten_he_dao_tao',
      ]),
      academicYear: pick(['nien_khoa', 'khoa_hoc']),
      status: pick(['hien_dien_sv', 'trang_thai', 'tinh_trang_hoc']),
      advisor: pick(['co_van_hoc_tap', 'ten_cvht', 'gvcn']),
    );
  }
}
// ---------------------------------------------------------------------------
// TIN TỨC / THÔNG BÁO CHUNG (w-locdsbaiviet)
// ---------------------------------------------------------------------------

PortalNoticeFeed parsePublicArticlesAsNoticeFeed(Map<String, dynamic> root) {
  final data = _asMap(root['data']);
  final rawList = _asList(data['ds_bai_viet']).isNotEmpty
      ? _asList(data['ds_bai_viet'])
      : (_asList(data['ds_tin_tuc']).isNotEmpty
          ? _asList(data['ds_tin_tuc'])
          : _asList(data['ds_thong_bao']));

  final items = rawList.map((e) {
    final m = _asMap(e);
    final rawBody = _asStr(m['noi_dung']).trim().isNotEmpty
        ? _asStr(m['noi_dung'])
        : _asStr(m['tom_tat'] ?? m['mo_ta']);
    final rawDate = m['ngay_dang_tin'] ?? m['ngay_hieu_luc'] ?? m['ngay_tao'];
    final parsedDate = _parseIsoDate(rawDate) ?? _parseDmyHms(rawDate);
    final attachments = <String>[
      for (final key in const [
        'duong_dan',
        'url',
        'link',
        'file_dinh_kem',
        'ten_file',
        'duong_dan_file',
        'url_file',
      ])
        if (_asTrimmed(m[key]).isNotEmpty) _asTrimmed(m[key]),
    ];
    final combinedBody = [
      if (rawBody.trim().isNotEmpty) rawBody,
      if (attachments.isNotEmpty) attachments.join('\n'),
    ].join('\n\n');

    return PortalNotice.fromJson({
      'id': m['id'] ?? m['ma_bai_viet'] ?? '',
      'tieu_de': m['tieu_de'] ?? m['ten_bai_viet'] ?? 'Tin tức',
      'noi_dung': combinedBody,
      'nguoi_gui': m['nguoi_dang'] ??
          m['ten_nguoi_dang'] ??
          m['don_vi'] ??
          'Thông báo chung',
      'doi_tuong_search': m['ten_loai'] ?? m['ky_hieu'] ?? 'Trang chủ',
      'ngay_gui': parsedDate?.toIso8601String() ?? _asTrimmed(rawDate),
      'is_phai_xem': m['is_noi_bat'] ?? false,
      'is_da_doc': true,
    });
  }).toList();

  return PortalNoticeFeed(
    totalItems: _asInt(data['total_items'], items.length),
    totalPages: _asInt(data['total_pages'], 1),
    unreadCount: 0,
    items: items,
  );
}

// ---------------------------------------------------------------------------
// MÔN HỌC MỞ CHO ĐĂNG KÝ (w-locdsnhomto)
// ---------------------------------------------------------------------------

class OpenCourseGroup {
  final String idToHoc;
  final String subjectCode;
  final String subjectName;
  final String groupCode;
  final double credits;
  final String className;
  final int maxSlots;
  final int remainingSlots;
  final String scheduleText;
  final bool isRegistered;
  final bool isEnabled;
  final String disabledReason;

  const OpenCourseGroup({
    required this.idToHoc,
    required this.subjectCode,
    required this.subjectName,
    required this.groupCode,
    required this.credits,
    required this.className,
    required this.maxSlots,
    required this.remainingSlots,
    required this.scheduleText,
    required this.isRegistered,
    required this.isEnabled,
    required this.disabledReason,
  });

  bool get hasSlots => remainingSlots > 0;
}

class OpenCoursesResponse {
  final List<OpenCourseGroup> items;
  final String message;

  const OpenCoursesResponse({
    required this.items,
    this.message = '',
  });

  factory OpenCoursesResponse.fromResponse(Map<String, dynamic> root) {
    final data = _asMap(root['data']);
    final message = _asTrimmed(
      root['message'] ?? data['thong_bao'] ?? data['message'],
    );

    final subjectNames = <String, String>{};
    for (final raw in _asList(data['ds_mon_hoc'])) {
      final m = _asMap(raw);
      final code = _asTrimmed(m['ma'] ?? m['ma_mon']);
      final name = _asTrimmed(m['ten'] ?? m['ten_mon']);
      if (code.isNotEmpty && name.isNotEmpty) {
        subjectNames[code] = name;
      }
    }

    final groups = <OpenCourseGroup>[];
    for (final raw in _asList(data['ds_nhom_to'])) {
      final m = _asMap(raw);
      final code = _asTrimmed(m['ma_mon']);
      final nameFromItem = _asTrimmed(m['ten_mon'] ?? m['ten_mon_hoc']);
      final name =
          nameFromItem.isNotEmpty ? nameFromItem : (subjectNames[code] ?? code);

      final nhom = _asTrimmed(m['nhom_to'] ?? m['nhom']);
      final to = _asTrimmed(m['to']);
      final groupLabel =
          (to.isNotEmpty && !nhom.contains(to)) ? '$nhom - Tổ $to' : nhom;

      final rawClass = m['lop'] ?? m['ten_lop'] ?? m['ds_lop'];
      final className = rawClass is List
          ? rawClass.map(_asTrimmed).where((e) => e.isNotEmpty).join(', ')
          : _asTrimmed(rawClass);

      groups.add(
        OpenCourseGroup(
          idToHoc: _asTrimmed(m['id_to_hoc'] ?? m['id']),
          subjectCode: code,
          subjectName: name,
          groupCode: groupLabel,
          credits: _asDouble(m['so_tc'] ?? m['so_tin_chi']),
          className: className,
          maxSlots: _asInt(m['sl_cp'] ?? m['si_so']),
          remainingSlots: _asInt(m['sl_cl'] ?? m['con_lai']),
          scheduleText: _stripHtml(_asStr(m['tkb'] ?? m['thoi_khoa_bieu'])),
          isRegistered: _asBool(m['is_dk']),
          isEnabled: m['enable'] == null ? true : _asBool(m['enable']),
          disabledReason: _asTrimmed(m['gc_enable'] ?? m['ly_do']),
        ),
      );
    }

    return OpenCoursesResponse(items: groups, message: message);
  }
}
