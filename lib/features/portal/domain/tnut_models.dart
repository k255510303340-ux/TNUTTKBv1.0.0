String _pickStr(Map<String, dynamic> json, List<String> keys,
    {String fallback = ''}) {
  for (final k in keys) {
    final v = json[k];
    if (v != null && v.toString().trim().isNotEmpty) {
      return v.toString().trim();
    }
  }
  return fallback;
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    return double.tryParse(value.replaceAll(',', '').trim()) ?? 0.0;
  }
  return 0.0;
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value.trim()) ??
        double.tryParse(value.trim())?.toInt() ??
        0;
  }
  return 0;
}

bool _toBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final s = value.trim().toLowerCase();
    return s == 'true' || s == '1' || s == 'x';
  }
  return false;
}

String _two(int n) => n.toString().padLeft(2, '0');

DateTime? parsePortalDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final dmy = RegExp(r'^(\d{1,2})[/\-](\d{1,2})[/\-](20\d{2})').firstMatch(s);
  if (dmy != null) {
    final d = int.tryParse(dmy.group(1)!);
    final m = int.tryParse(dmy.group(2)!);
    final y = int.tryParse(dmy.group(3)!);
    if (d != null && m != null && y != null) {
      return DateTime(y, m, d);
    }
  }
  final iso = DateTime.tryParse(s);
  if (iso != null) {
    return DateTime(iso.year, iso.month, iso.day);
  }
  return null;
}

String formatPortalDate(String raw) {
  final dt = parsePortalDate(raw);
  if (dt == null) return raw.trim();
  return '${_two(dt.day)}/${_two(dt.month)}/${dt.year}';
}

class PeriodTimeSlot {
  final int period;
  final String session;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;

  const PeriodTimeSlot({
    required this.period,
    required this.session,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
  });

  String get startText => '${_two(startHour)}:${_two(startMinute)}';
  String get endText => '${_two(endHour)}:${_two(endMinute)}';
  String get rangeText => '$startText - $endText';
}

class TnutPeriodSchedule {
  static const Map<int, PeriodTimeSlot> slots = {
    1: PeriodTimeSlot(
      period: 1,
      session: 'Sáng',
      startHour: 7,
      startMinute: 15,
      endHour: 8,
      endMinute: 30,
    ),
    2: PeriodTimeSlot(
      period: 2,
      session: 'Sáng',
      startHour: 8,
      startMinute: 40,
      endHour: 9,
      endMinute: 55,
    ),
    3: PeriodTimeSlot(
      period: 3,
      session: 'Sáng',
      startHour: 10,
      startMinute: 5,
      endHour: 11,
      endMinute: 20,
    ),
    4: PeriodTimeSlot(
      period: 4,
      session: 'Chiều',
      startHour: 13,
      startMinute: 0,
      endHour: 14,
      endMinute: 15,
    ),
    5: PeriodTimeSlot(
      period: 5,
      session: 'Chiều',
      startHour: 14,
      startMinute: 25,
      endHour: 15,
      endMinute: 40,
    ),
    6: PeriodTimeSlot(
      period: 6,
      session: 'Chiều',
      startHour: 15,
      startMinute: 50,
      endHour: 17,
      endMinute: 5,
    ),
    7: PeriodTimeSlot(
      period: 7,
      session: 'Tối',
      startHour: 18,
      startMinute: 15,
      endHour: 19,
      endMinute: 30,
    ),
    8: PeriodTimeSlot(
      period: 8,
      session: 'Tối',
      startHour: 19,
      startMinute: 40,
      endHour: 20,
      endMinute: 55,
    ),
  };

  static PeriodTimeSlot? of(int period) => slots[period];

  static String formatRange(int startPeriod, int endPeriod) {
    final start = slots[startPeriod];
    final end = slots[endPeriod];
    if (start == null || end == null) return '';
    return '${start.startText} - ${end.endText}';
  }
}

class SemesterOption {
  final String code;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isCurrent;

  const SemesterOption({
    required this.code,
    required this.name,
    this.startDate,
    this.endDate,
    this.isCurrent = false,
  });

  factory SemesterOption.fromJson(
    Map<String, dynamic> json, {
    String? serverCurrentCode,
  }) {
    final code = _pickStr(json, ['hoc_ky', 'ma_hoc_ky', 'code']);
    final name = _pickStr(json, ['ten_hoc_ky', 'ten', 'name'], fallback: code);
    final startDate = parsePortalDate(
      _pickStr(
          json, ['ngay_bat_dau_hk', 'ngay_bat_dau', 'tu_ngay', 'start_date']),
    );
    final endDate = parsePortalDate(
      _pickStr(
          json, ['ngay_ket_thuc_hk', 'ngay_ket_thuc', 'den_ngay', 'end_date']),
    );

    final normalizedServerCode = (serverCurrentCode ?? '').trim();
    final matchedServerCode = normalizedServerCode.isNotEmpty &&
        normalizedServerCode != '0' &&
        code == normalizedServerCode;
    final flagFromItem = _toBool(
      json['is_hoc_ky_hien_hanh'] ??
          json['is_hien_tai'] ??
          json['is_current'] ??
          json['mac_dinh'],
    );

    return SemesterOption(
      code: code,
      name: name,
      startDate: startDate,
      endDate: endDate,
      isCurrent: matchedServerCode || flagFromItem,
    );
  }
}

/// Chọn học kỳ mặc định dựa hoàn toàn vào dữ liệu thật từ API cổng trường.
String? resolveDefaultSemesterCode(
  List<SemesterOption> semesters, {
  DateTime? now,
}) {
  if (semesters.isEmpty) return null;

  // 1. Ưu tiên tuyệt đối cờ kỳ hiện hành từ API (hoc_ky_theo_ngay_hien_tai / is_hoc_ky_hien_hanh)
  for (final s in semesters) {
    if (s.isCurrent) return s.code;
  }

  // 2. Nếu API trả ngày bắt đầu / kết thúc của từng học kỳ, tìm kỳ chứa ngày hôm nay
  final rawNow = now ?? DateTime.now();
  final today = DateTime(rawNow.year, rawNow.month, rawNow.day);

  for (final s in semesters) {
    final start = s.startDate;
    final end = s.endDate;
    if (start != null &&
        end != null &&
        !today.isBefore(start) &&
        !today.isAfter(end)) {
      return s.code;
    }
  }

  // 3. Nếu đang nghỉ giữa 2 kỳ: chọn kỳ sắp tới gần nhất, nếu không có thì chọn kỳ vừa kết thúc
  SemesterOption? nearestUpcoming;
  SemesterOption? latestEnded;
  for (final s in semesters) {
    final start = s.startDate;
    final end = s.endDate;
    if (start != null && start.isAfter(today)) {
      if (nearestUpcoming == null ||
          start.isBefore(nearestUpcoming.startDate!)) {
        nearestUpcoming = s;
      }
    }
    if (end != null && end.isBefore(today)) {
      if (latestEnded == null || end.isAfter(latestEnded.endDate!)) {
        latestEnded = s;
      }
    }
  }
  if (nearestUpcoming != null) return nearestUpcoming.code;
  if (latestEnded != null) return latestEnded.code;

  // 4. Fallback cuối nếu API không trả cờ lẫn ngày
  return semesters.first.code;
}

class ScheduleItem {
  final String subjectCode;
  final String subjectName;
  final String room;
  final String dayOfWeek;
  final String periods;
  final String timeRange;
  final String lecturer;
  final String classGroup;
  final String studyDate;
  final String weekLabel;
  final DateTime? weekStart;
  final DateTime? weekEnd;
  final int startPeriod;
  final int periodCount;

  const ScheduleItem({
    required this.subjectCode,
    required this.subjectName,
    required this.room,
    required this.dayOfWeek,
    required this.periods,
    required this.timeRange,
    required this.lecturer,
    this.classGroup = '',
    this.studyDate = '',
    this.weekLabel = '',
    this.weekStart,
    this.weekEnd,
    this.startPeriod = 0,
    this.periodCount = 0,
  });

  int get dayOrder => switch (dayOfWeek) {
        'Thứ 2' => 2,
        'Thứ 3' => 3,
        'Thứ 4' => 4,
        'Thứ 5' => 5,
        'Thứ 6' => 6,
        'Thứ 7' => 7,
        'CN' || 'Chủ nhật' => 8,
        _ => 9,
      };

  int get resolvedStartPeriod {
    if (startPeriod > 0) return startPeriod;
    final match = RegExp(r'\d+').firstMatch(periods);
    final parsed = match != null ? int.tryParse(match.group(0) ?? '') : null;
    return (parsed != null && parsed > 0) ? parsed : 1;
  }

  int get resolvedPeriodCount {
    if (periodCount > 0) return periodCount;
    final matches = RegExp(r'\d+').allMatches(periods).toList();
    if (matches.length >= 2) {
      final start = int.tryParse(matches[0].group(0) ?? '');
      final end = int.tryParse(matches[1].group(0) ?? '');
      if (start != null && end != null && end >= start) {
        return end - start + 1;
      }
    }
    return 1;
  }

  int get resolvedEndPeriod => resolvedStartPeriod + resolvedPeriodCount - 1;

  String get resolvedTimeRange {
    if (timeRange.trim().isNotEmpty) return timeRange.trim();
    return TnutPeriodSchedule.formatRange(
      resolvedStartPeriod,
      resolvedEndPeriod,
    );
  }

  DateTime? get resolvedDate {
    final parsed = parsePortalDate(studyDate);
    if (parsed != null) return parsed;
    if (weekStart != null && dayOrder >= 2 && dayOrder <= 8) {
      final monday = DateTime(
        weekStart!.year,
        weekStart!.month,
        weekStart!.day - (weekStart!.weekday - 1),
      );
      return DateTime(monday.year, monday.month, monday.day + (dayOrder - 2));
    }
    return null;
  }

  DateTime? get resolvedStartDateTime {
    final date = resolvedDate;
    final slot = TnutPeriodSchedule.of(resolvedStartPeriod);
    if (date == null || slot == null) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      slot.startHour,
      slot.startMinute,
    );
  }

  DateTime? get resolvedEndDateTime {
    final date = resolvedDate;
    final slot = TnutPeriodSchedule.of(resolvedEndPeriod);
    if (date == null || slot == null) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      slot.endHour,
      slot.endMinute,
    );
  }

  factory ScheduleItem.fromJson(
    Map<String, dynamic> json, {
    String weekLabel = '',
    DateTime? weekStart,
    DateTime? weekEnd,
  }) {
    final rawDay = _pickStr(json, ['thu', 'thu_kieu_so', 'day_of_week']);
    final normalizedDay = switch (rawDay) {
      '2' => 'Thứ 2',
      '3' => 'Thứ 3',
      '4' => 'Thứ 4',
      '5' => 'Thứ 5',
      '6' => 'Thứ 6',
      '7' => 'Thứ 7',
      '8' || '1' || 'CN' || 'Chủ nhật' => 'CN',
      _ => rawDay,
    };

    final tietBatDau = _pickStr(json, ['tiet_bat_dau']);
    final startPeriod = _toInt(tietBatDau);
    final soTiet = _toInt(json['so_tiet']);
    final computedPeriods = (tietBatDau.isNotEmpty && soTiet > 0)
        ? 'Tiết $startPeriod - ${startPeriod + soTiet - 1}'
        : _pickStr(json, ['tiet', 'periods']);

    final rawDate = _pickStr(json, ['ngay_hoc', 'ngay']);

    return ScheduleItem(
      subjectCode: _pickStr(json, ['ma_mon', 'ma_hoc_phan', 'subject_code']),
      subjectName: _pickStr(
        json,
        ['ten_mon', 'ten_mon_hoc', 'ten_hoc_phan', 'subject_name'],
        fallback: 'Chưa rõ môn học',
      ),
      room: _pickStr(json, ['ma_phong', 'ten_phong', 'phong', 'room'],
          fallback: 'N/A'),
      dayOfWeek: normalizedDay,
      periods: computedPeriods,
      timeRange: _pickStr(json, ['gio_hoc', 'khung_gio', 'time_range']),
      lecturer: _pickStr(
        json,
        ['ten_giang_vien', 'giang_vien', 'lecturer'],
        fallback: 'Đang cập nhật',
      ),
      classGroup: _pickStr(json, ['ma_nhom', 'nhom_to', 'nhom']),
      studyDate: formatPortalDate(rawDate),
      weekLabel: weekLabel,
      weekStart: weekStart,
      weekEnd: weekEnd,
      startPeriod: startPeriod,
      periodCount: soTiet,
    );
  }
}

class ExamItem {
  final String subjectCode;
  final String subjectName;
  final String examDate;
  final String examTime;
  final String duration;
  final String room;
  final String seatNumber;
  final String examFormat;

  const ExamItem({
    required this.subjectCode,
    required this.subjectName,
    required this.examDate,
    required this.examTime,
    required this.duration,
    required this.room,
    required this.seatNumber,
    this.examFormat = 'Trực tiếp',
  });

  factory ExamItem.fromJson(Map<String, dynamic> json) {
    return ExamItem(
      subjectCode: _pickStr(json, ['ma_mon', 'ma_hoc_phan']),
      subjectName:
          _pickStr(json, ['ten_mon', 'ten_mon_hoc'], fallback: 'Chưa rõ môn'),
      examDate: _pickStr(json, ['ngay_thi', 'exam_date']),
      examTime: _pickStr(json, ['gio_bat_dau', 'gio_thi', 'exam_time']),
      duration: _pickStr(json, ['so_phut', 'thoi_luong', 'duration'],
          fallback: '90 phút'),
      room: _pickStr(json, ['ma_phong', 'phong_thi', 'ten_phong'],
          fallback: 'Đang cập nhật'),
      seatNumber: _pickStr(json, ['so_bao_danh', 'sbd', 'seat_number']),
      examFormat:
          _pickStr(json, ['hinh_thuc_thi', 'hinh_thuc'], fallback: 'Trực tiếp'),
    );
  }
}

class TuitionItem {
  final String semester;
  final int credits;
  final double totalAmount;
  final double paidAmount;
  final String deadline;

  const TuitionItem({
    required this.semester,
    required this.credits,
    required this.totalAmount,
    required this.paidAmount,
    this.deadline = '',
  });

  double get remainingAmount {
    final diff = totalAmount - paidAmount;
    return diff > 0 ? diff : 0;
  }

  bool get isFullyPaid => remainingAmount <= 0;

  double get progress {
    if (totalAmount <= 0) return 1.0;
    return (paidAmount / totalAmount).clamp(0.0, 1.0);
  }

  factory TuitionItem.fromJson(Map<String, dynamic> json) {
    return TuitionItem(
      semester: _pickStr(json, ['ten_hoc_ky', 'hoc_ky', 'semester'],
          fallback: 'Học kỳ'),
      credits: _toInt(json['so_tin_chi'] ?? json['tong_tin_chi']),
      totalAmount:
          _toDouble(json['hoc_phi'] ?? json['phai_thu'] ?? json['tong_tien']),
      paidAmount: _toDouble(json['da_thu'] ?? json['da_dong']),
      deadline: _pickStr(json, ['han_nop', 'ngay_het_han']),
    );
  }
}

class GradeItem {
  final String semester;
  final String subjectCode;
  final String subjectName;
  final int credits;
  final double score10;
  final double score4;
  final String letterGrade;

  const GradeItem({
    required this.semester,
    required this.subjectCode,
    required this.subjectName,
    required this.credits,
    required this.score10,
    required this.score4,
    required this.letterGrade,
  });

  factory GradeItem.fromJson(Map<String, dynamic> json) {
    final hasDiemTk =
        json['diem_tk'] != null && json['diem_tk'].toString().trim().isNotEmpty;
    return GradeItem(
      semester: _pickStr(json, ['ten_hoc_ky', 'hoc_ky']),
      subjectCode: _pickStr(json, ['ma_mon', 'ma_hoc_phan']),
      subjectName: _pickStr(json, ['ten_mon', 'ten_mon_hoc']),
      credits: _toInt(json['so_tin_chi']),
      score10: _toDouble(
        json['diem_tk'] ?? json['diem_10'] ?? json['diem_tk_so'],
      ),
      score4: _toDouble(
        json['diem_tk_4'] ??
            json['diem_he_4'] ??
            json['diem_4'] ??
            (hasDiemTk ? json['diem_tk_so'] : null),
      ),
      letterGrade: _pickStr(json, ['diem_tk_chu', 'diem_chu']),
    );
  }
}

String classifyGpa4(double gpa4) {
  if (gpa4 >= 3.6) return 'Xuất sắc';
  if (gpa4 >= 3.2) return 'Giỏi';
  if (gpa4 >= 2.5) return 'Khá';
  if (gpa4 >= 2.0) return 'Trung bình';
  if (gpa4 >= 1.0) return 'Yếu';
  if (gpa4 > 0) return 'Kém';
  return 'Chưa xếp loại';
}

class SemesterGradeSummary {
  final String semesterCode;
  final String semesterName;
  final double gpa4;
  final double gpa10;
  final int creditsPassed;
  final int totalCredits;
  final double cumulativeGpa4;
  final double cumulativeGpa10;
  final int cumulativeCredits;
  final String classification;
  final String cumulativeClassification;
  final List<GradeItem> courses;

  const SemesterGradeSummary({
    required this.semesterCode,
    required this.semesterName,
    required this.gpa4,
    required this.gpa10,
    required this.creditsPassed,
    required this.totalCredits,
    this.cumulativeGpa4 = 0,
    this.cumulativeGpa10 = 0,
    this.cumulativeCredits = 0,
    this.classification = '',
    this.cumulativeClassification = '',
    this.courses = const [],
  });

  String get displayRank =>
      classification.isNotEmpty ? classification : classifyGpa4(gpa4);
}

class GradeOverview {
  final double cumulativeGpa4;
  final double cumulativeGpa10;
  final int cumulativeCredits;
  final String classification;
  final List<SemesterGradeSummary> semesters;
  final bool isFromServer;

  const GradeOverview({
    required this.cumulativeGpa4,
    required this.cumulativeGpa10,
    required this.cumulativeCredits,
    required this.classification,
    required this.semesters,
    this.isFromServer = false,
  });

  String get displayRank =>
      classification.isNotEmpty ? classification : classifyGpa4(cumulativeGpa4);

  int get totalCourses =>
      semesters.fold<int>(0, (sum, sem) => sum + sem.courses.length);
}
