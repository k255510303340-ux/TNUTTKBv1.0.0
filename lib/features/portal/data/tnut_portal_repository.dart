import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';

class TnutPortalRepository {
  final TnutApiClient _client;

  TnutPortalRepository(this._client);

  Map<String, dynamic> _toMap(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v));
        }
      } catch (_) {}
      return {};
    }
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry(k.toString(), v));
    return {};
  }

  List<dynamic> _toList(dynamic value) => value is List ? value : const [];

  String _str(dynamic v) => v == null ? '' : v.toString().trim();

  double _numDouble(dynamic v) {
    if (v is num) return v.toDouble();
    final cleaned = _str(v).replaceAll(',', '.');
    return double.tryParse(cleaned) ?? 0;
  }

  int _numInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    final raw = _str(v).replaceAll(',', '.');
    return int.tryParse(raw) ?? (double.tryParse(raw)?.round() ?? 0);
  }

  bool _numBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = _str(v).toLowerCase();
    return s == 'true' || s == '1' || s == 'x';
  }

  double _letterToGpa4(String letter) {
    return switch (letter.trim().toUpperCase()) {
      'A+' || 'A' => 4.0,
      'B+' => 3.5,
      'B' => 3.0,
      'C+' => 2.5,
      'C' => 2.0,
      'D+' => 1.5,
      'D' => 1.0,
      'F' => 0.0,
      _ => -1.0,
    };
  }

  double _score10ToGpa4(double score10) {
    if (score10 >= 8.5) return 4.0;
    if (score10 >= 7.8) return 3.5;
    if (score10 >= 7.0) return 3.0;
    if (score10 >= 6.3) return 2.5;
    if (score10 >= 5.5) return 2.0;
    if (score10 >= 4.8) return 1.5;
    if (score10 >= 4.0) return 1.0;
    return 0.0;
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await _client.postJson(TnutConfig.fullPath(path), body);
      return _toMap(res.data);
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<List<SemesterOption>> fetchSemesters({bool isDemo = false}) async {
    if (isDemo) {
      return const [
        SemesterOption(
          code: '20262',
          name: 'Học kỳ 2 - Năm học 2026-2027',
          isCurrent: true,
        ),
        SemesterOption(code: '20261', name: 'Học kỳ 1 - Năm học 2026-2027'),
      ];
    }

    final root = _toMap(
      await _post(TnutConfig.semestersPath, const {
        'filter': {'is_tieng_anh': null},
        'additional': {
          'paging': {'limit': 100, 'page': 1},
          'ordering': [
            {'name': 'hoc_ky', 'order_type': 1},
          ],
        },
      }),
    );

    final data = _toMap(root['data']);
    final serverCurrentCode = _str(
      data['hoc_ky_theo_ngay_hien_tai'] ??
          data['hoc_ky_hien_hanh'] ??
          data['hoc_ky_hien_tai'] ??
          data['hoc_ky_mac_dinh'] ??
          root['hoc_ky_theo_ngay_hien_tai'] ??
          root['hoc_ky_hien_hanh'],
    );

    final list = _toList(data['ds_hoc_ky']);
    return list
        .map(
          (e) => SemesterOption.fromJson(
            _toMap(e),
            serverCurrentCode: serverCurrentCode,
          ),
        )
        .where((s) => s.code.isNotEmpty)
        .toList();
  }

  Future<List<ScheduleItem>> fetchSchedules({
    String? semesterCode,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const [
        ScheduleItem(
          dayOfWeek: 'Thứ 2',
          subjectName: 'Lập trình di động',
          subjectCode: 'IT401',
          room: 'A1-204',
          periods: 'Tiết 1 - 3',
          timeRange: '07:15 - 11:20',
          lecturer: 'GV mẫu',
          weekLabel: 'Tuần mẫu',
          startPeriod: 1,
          periodCount: 3,
        ),
      ];
    }

    final hocKy = int.tryParse(semesterCode ?? '');
    final root = _toMap(
      await _post(TnutConfig.schedulesPath, {
        'filter': {
          'hoc_ky': hocKy,
          'ten_hoc_ky': '',
        },
        'additional': {
          'paging': {'limit': 100, 'page': 1},
          'ordering': [
            {'name': null, 'order_type': null},
          ],
        },
      }),
    );

    final data = _toMap(root['data']);
    final weeks = _toList(data['ds_tuan_tkb']);
    final items = <ScheduleItem>[];

    for (final w in weeks) {
      final weekMap = _toMap(w);
      final weekLabel = _str(
        weekMap['thong_tin_tuan'] ?? weekMap['tuan_hoc_ky'],
      );
      final weekStart = parsePortalDate(_str(weekMap['ngay_bat_dau']));
      final weekEnd = parsePortalDate(_str(weekMap['ngay_ket_thuc']));

      for (final slot in _toList(weekMap['ds_thoi_khoa_bieu'])) {
        final item = ScheduleItem.fromJson(
          _toMap(slot),
          weekLabel: weekLabel,
          weekStart: weekStart,
          weekEnd: weekEnd,
        );
        if (item.subjectName.isNotEmpty) {
          items.add(item);
        }
      }
    }
    return items;
  }

  Future<List<ExamItem>> fetchExams({
    String? semesterCode,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const [
        ExamItem(
          subjectName: 'Lập trình di động',
          subjectCode: 'IT401',
          examDate: '20/06/2026',
          examTime: '07:30',
          room: 'A2-301',
          duration: '90 phút',
          seatNumber: '12',
        ),
      ];
    }

    final hocKy = int.tryParse(semesterCode ?? '');
    final root = _toMap(
      await _post(TnutConfig.examsPath, {
        'filter': {
          'hoc_ky': hocKy,
          'is_giua_ky': false,
        },
        'additional': {
          'paging': {'limit': 100, 'page': 1},
          'ordering': [
            {'name': null, 'order_type': null},
          ],
        },
      }),
    );

    final data = _toMap(root['data']);
    final list = _toList(data['ds_lich_thi']);
    return list.map((e) => ExamItem.fromJson(_toMap(e))).toList();
  }

  Future<List<TuitionItem>> fetchTuitions({bool isDemo = false}) async {
    if (isDemo) {
      return const [
        TuitionItem(
          semester: 'Học kỳ 1 - Năm học 2026-2027',
          credits: 18,
          totalAmount: 8500000,
          paidAmount: 8500000,
          deadline: '',
        ),
      ];
    }

    final root = _toMap(await _post(TnutConfig.tuitionsPath, const {}));
    final data = _toMap(root['data']);
    final list = _toList(data['ds_hoc_phi_hoc_ky']);
    return list.map((e) => TuitionItem.fromJson(_toMap(e))).toList();
  }

  Future<GradeOverview> fetchGradeOverview({bool isDemo = false}) async {
    if (isDemo) {
      return const GradeOverview(
        cumulativeGpa4: 3.45,
        cumulativeGpa10: 8.24,
        cumulativeCredits: 12,
        classification: 'Giỏi',
        isFromServer: false,
        semesters: [
          SemesterGradeSummary(
            semesterCode: '20262',
            semesterName: 'Học kỳ 2 - Năm học 2026-2027',
            gpa4: 3.67,
            gpa10: 8.55,
            creditsPassed: 6,
            totalCredits: 6,
            cumulativeGpa4: 3.45,
            cumulativeGpa10: 8.24,
            cumulativeCredits: 12,
            classification: 'Xuất sắc',
            cumulativeClassification: 'Giỏi',
            courses: [
              GradeItem(
                semester: 'Học kỳ 2 - Năm học 2026-2027',
                subjectCode: 'IT401',
                subjectName: 'Lập trình di động',
                credits: 3,
                score10: 8.8,
                score4: 4.0,
                letterGrade: 'A',
              ),
              GradeItem(
                semester: 'Học kỳ 2 - Năm học 2026-2027',
                subjectCode: 'IT405',
                subjectName: 'Công nghệ phần mềm',
                credits: 3,
                score10: 8.3,
                score4: 3.5,
                letterGrade: 'B+',
              ),
            ],
          ),
          SemesterGradeSummary(
            semesterCode: '20261',
            semesterName: 'Học kỳ 1 - Năm học 2026-2027',
            gpa4: 3.25,
            gpa10: 7.93,
            creditsPassed: 6,
            totalCredits: 6,
            cumulativeGpa4: 3.25,
            cumulativeGpa10: 7.93,
            cumulativeCredits: 6,
            classification: 'Giỏi',
            cumulativeClassification: 'Giỏi',
            courses: [
              GradeItem(
                semester: 'Học kỳ 1 - Năm học 2026-2027',
                subjectCode: 'IT302',
                subjectName: 'Cơ sở dữ liệu',
                credits: 3,
                score10: 8.1,
                score4: 3.5,
                letterGrade: 'B+',
              ),
              GradeItem(
                semester: 'Học kỳ 1 - Năm học 2026-2027',
                subjectCode: 'IT309',
                subjectName: 'Mạng máy tính',
                credits: 3,
                score10: 7.7,
                score4: 3.0,
                letterGrade: 'B',
              ),
            ],
          ),
        ],
      );
    }

    final root = _toMap(
      await _post(
        '${TnutConfig.gradesPath}?hien_thi_mon_theo_hkdk=false',
        const {},
      ),
    );
    final data = _toMap(root['data']);
    final rawSemesters = _toList(data['ds_diem_hocky']);

    final summaries = <SemesterGradeSummary>[];
    final bestCourseByCode = <String, GradeItem>{};

    for (final sem in rawSemesters) {
      final semMap = _toMap(sem);
      final hk = _str(semMap['hoc_ky']);
      final semName = _str(semMap['ten_hoc_ky']).isNotEmpty
          ? _str(semMap['ten_hoc_ky'])
          : (hk.isNotEmpty ? 'Học kỳ $hk' : 'Học kỳ');

      final courses = <GradeItem>[];
      var semTotalCredits = 0;
      var semPassedCredits = 0;
      var semGpaCredits = 0;
      var semWeighted4 = 0.0;
      var semWeighted10 = 0.0;

      for (final course in _toList(semMap['ds_diem_mon_hoc'])) {
        final m = _toMap(course);
        final credits = _numInt(m['so_tin_chi']);
        final letter = _str(m['diem_tk_chu'] ?? m['diem_chu']);
        final hasDiemTk = _str(m['diem_tk']).isNotEmpty;
        final rawDiemTkSo = _numDouble(m['diem_tk_so']);
        final score10 = hasDiemTk
            ? _numDouble(m['diem_tk'])
            : _numDouble(m['diem_10'] ?? (rawDiemTkSo > 4 ? rawDiemTkSo : 0));

        var score4 = _numDouble(
          m['diem_tk_4'] ?? m['diem_he_4'] ?? m['diem_4'],
        );
        if (score4 <= 0 && hasDiemTk && rawDiemTkSo > 0 && rawDiemTkSo <= 4.0) {
          score4 = rawDiemTkSo;
        }
        if (score4 <= 0 && letter.isNotEmpty) {
          final fromLetter = _letterToGpa4(letter);
          if (fromLetter >= 0) score4 = fromLetter;
        }
        if (score4 <= 0 && score10 > 0) {
          score4 = _score10ToGpa4(score10);
        }

        final item = GradeItem(
          semester: semName,
          subjectCode: _str(m['ma_mon'] ?? m['ma_hoc_phan']),
          subjectName: _str(m['ten_mon'] ?? m['ten_mon_hoc']),
          credits: credits,
          score10: score10,
          score4: score4,
          letterGrade: letter,
        );
        courses.add(item);

        semTotalCredits += credits;
        final excluded = _numBool(m['khong_tinh_diem_tbtl']);
        final upperLetter = letter.toUpperCase();
        final isExempt =
            upperLetter == 'M' || upperLetter == 'P' || upperLetter == 'R';
        final hasScore = score10 > 0 || upperLetter == 'F';
        final passed = m['ket_qua'] != null
            ? _numInt(m['ket_qua']) == 1
            : (isExempt || (score10 >= 4.0 && upperLetter != 'F'));

        if (passed && credits > 0) {
          semPassedCredits += credits;
        }
        if (!excluded && !isExempt && hasScore && credits > 0) {
          semGpaCredits += credits;
          semWeighted4 += score4 * credits;
          semWeighted10 += score10 * credits;

          final key =
              item.subjectCode.isNotEmpty ? item.subjectCode : item.subjectName;
          final prev = bestCourseByCode[key];
          if (prev == null || item.score10 >= prev.score10) {
            bestCourseByCode[key] = item;
          }
        }
      }

      final apiSemGpa4 = _numDouble(
        semMap['dtb_hk_he4'] ?? semMap['dtb_hk_he_4'],
      );
      final apiSemGpa10 = _numDouble(
        semMap['dtb_hk_he10'] ?? semMap['dtb_hk_he_10'],
      );
      final apiSemPassedCredits = _numInt(
        semMap['so_tin_chi_dat_hk'] ?? semMap['so_tc_dat_hk'],
      );
      final apiCumGpa4 = _numDouble(
        semMap['dtb_tich_luy_he_4'] ?? semMap['dtb_tich_luy_he4'],
      );
      final apiCumGpa10 = _numDouble(
        semMap['dtb_tich_luy_he_10'] ?? semMap['dtb_tich_luy_he10'],
      );
      final apiCumCredits = _numInt(
        semMap['so_tin_chi_dat_tich_luy'] ?? semMap['so_tc_dat_tich_luy'],
      );

      final resolvedSemGpa4 = apiSemGpa4 > 0
          ? apiSemGpa4
          : (semGpaCredits > 0 ? semWeighted4 / semGpaCredits : 0.0);
      final resolvedSemGpa10 = apiSemGpa10 > 0
          ? apiSemGpa10
          : (semGpaCredits > 0 ? semWeighted10 / semGpaCredits : 0.0);

      summaries.add(
        SemesterGradeSummary(
          semesterCode: hk,
          semesterName: semName,
          gpa4: resolvedSemGpa4,
          gpa10: resolvedSemGpa10,
          creditsPassed:
              apiSemPassedCredits > 0 ? apiSemPassedCredits : semPassedCredits,
          totalCredits: semTotalCredits,
          cumulativeGpa4: apiCumGpa4,
          cumulativeGpa10: apiCumGpa10,
          cumulativeCredits: apiCumCredits,
          classification: _str(
            semMap['xep_loai_tkb_hk'] ?? semMap['xep_loai_hk'],
          ),
          cumulativeClassification: _str(
            semMap['xep_loai_tkb_tich_luy'] ?? semMap['xep_loai_tich_luy'],
          ),
          courses: courses,
        ),
      );
    }

    // Sắp xếp học kỳ mới nhất lên đầu theo mã học kỳ giảm dần.
    summaries.sort((a, b) => b.semesterCode.compareTo(a.semesterCode));

    // Lấy GPA tích lũy chính thức từ cổng trường (ưu tiên cấp root hoặc kỳ mới nhất có số liệu).
    var cumGpa4 = _numDouble(
      data['dtb_tich_luy_he_4'] ?? data['dtb_tich_luy_he4'],
    );
    var cumGpa10 = _numDouble(
      data['dtb_tich_luy_he_10'] ?? data['dtb_tich_luy_he10'],
    );
    var cumCredits = _numInt(
      data['so_tin_chi_dat_tich_luy'] ?? data['so_tc_dat_tich_luy'],
    );
    var cumRank = _str(
      data['xep_loai_tkb_tich_luy'] ?? data['xep_loai_tich_luy'],
    );

    for (final s in summaries) {
      if (cumGpa4 <= 0 && s.cumulativeGpa4 > 0) cumGpa4 = s.cumulativeGpa4;
      if (cumGpa10 <= 0 && s.cumulativeGpa10 > 0) cumGpa10 = s.cumulativeGpa10;
      if (cumCredits <= 0 && s.cumulativeCredits > 0) {
        cumCredits = s.cumulativeCredits;
      }
      if (cumRank.isEmpty && s.cumulativeClassification.isNotEmpty) {
        cumRank = s.cumulativeClassification;
      }
      if (cumGpa4 > 0 && cumGpa10 > 0 && cumCredits > 0) break;
    }

    final fromServer = cumGpa4 > 0 || cumGpa10 > 0;

    // Fallback tự tính theo trọng số tín chỉ (lấy điểm cao nhất nếu học cải thiện).
    if (!fromServer && bestCourseByCode.isNotEmpty) {
      var totalGpaCredits = 0;
      var totalPassed = 0;
      var sum4 = 0.0;
      var sum10 = 0.0;

      for (final c in bestCourseByCode.values) {
        totalGpaCredits += c.credits;
        sum4 += c.score4 * c.credits;
        sum10 += c.score10 * c.credits;
        if (c.score10 >= 4.0 && c.letterGrade.toUpperCase() != 'F') {
          totalPassed += c.credits;
        }
      }
      if (totalGpaCredits > 0) {
        cumGpa4 = sum4 / totalGpaCredits;
        cumGpa10 = sum10 / totalGpaCredits;
      }
      if (cumCredits <= 0) {
        cumCredits = totalPassed;
      }
    }

    return GradeOverview(
      cumulativeGpa4: cumGpa4,
      cumulativeGpa10: cumGpa10,
      cumulativeCredits: cumCredits,
      classification: cumRank,
      semesters: summaries,
      isFromServer: fromServer,
    );
  }

  Future<List<GradeItem>> fetchGrades({
    String? semesterCode,
    bool isDemo = false,
  }) async {
    final overview = await fetchGradeOverview(isDemo: isDemo);
    if (semesterCode != null && semesterCode.isNotEmpty) {
      for (final sem in overview.semesters) {
        if (sem.semesterCode == semesterCode) {
          return sem.courses;
        }
      }
    }
    return [
      for (final sem in overview.semesters) ...sem.courses,
    ];
  }
}
