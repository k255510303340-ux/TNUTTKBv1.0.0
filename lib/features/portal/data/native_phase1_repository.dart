import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase1_models.dart';

class NativePhase1Repository {
  final Dio _dio;

  NativePhase1Repository({required Dio dio}) : _dio = dio;

  dynamic _decodeDynamic(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    }
    return raw;
  }

  Map<String, dynamic> _toMap(dynamic raw) {
    final decoded = _decodeDynamic(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry('$k', v));
    }
    return const {};
  }

  Future<SemesterScheduleResponse> fetchSemesterSchedule(
    UniversityProfile school, {
    required String semesterCode,
    int loaiDoiTuong = 1,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const SemesterScheduleResponse(
        totalItems: 2,
        entries: [
          SemesterScheduleEntry(
            idToHoc: 'demo_1',
            maMon: 'B103BK1',
            tenMon: 'Pickleball 1',
            soTc: '1',
            nhomTo: '62KC4',
            soTietLt: 0,
            soTietTh: 15,
            tenLop: 'K62TĐ - CTM.K01',
            tkb: '12345678--------',
            tooltip: '08/12/2026 đến 26/01/2027',
            thu: 3,
            tbd: 1,
            soTiet: 2,
            tuGio: '07:15',
            denGio: '09:55',
            phong: 'SPICK2',
            gv: 'V.T.Khiêm',
            dtGv: '',
            gcToHoc: '',
            linkHocOnline: '',
            isDayBu: false,
            dayPhongHk: 'Sân TD',
            diaChiCoSo: '',
          ),
          SemesterScheduleEntry(
            idToHoc: 'demo_1',
            maMon: 'B103BK1',
            tenMon: 'Pickleball 1',
            soTc: '1',
            nhomTo: '62KC4',
            soTietLt: 0,
            soTietTh: 15,
            tenLop: 'K62TĐ - CTM.K01',
            tkb: '----------12----',
            tooltip: '16/02/2027 đến 23/02/2027',
            thu: 3,
            tbd: 1,
            soTiet: 2,
            tuGio: '07:15',
            denGio: '09:55',
            phong: 'SPICK2',
            gv: 'V.T.Khiêm',
            dtGv: '',
            gcToHoc: '',
            linkHocOnline: '',
            isDayBu: false,
            dayPhongHk: 'Sân TD',
            diaChiCoSo: '',
          ),
        ],
      );
    }

    final url = school.fullApiUrl(TnutConfig.semesterSchedulePath);
    final hocKy = int.tryParse(semesterCode.trim()) ?? semesterCode.trim();
    final res = await _dio.post<dynamic>(
      url,
      data: {
        'hoc_ky': hocKy,
        'loai_doi_tuong': loaiDoiTuong,
        'id_du_lieu': null,
      },
    );
    return SemesterScheduleResponse.fromResponse(_toMap(res.data));
  }

  Future<List<PrerequisiteTypeOption>> _fetchPrerequisiteTypes(
    UniversityProfile school,
  ) async {
    try {
      final url = school.fullApiUrl(TnutConfig.prerequisiteTypesPath);
      final res = await _dio.post<dynamic>(
        url,
        data: const <String, dynamic>{},
      );
      final decoded = _decodeDynamic(res.data);
      List<dynamic> rawList = const [];
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final data = decoded['data'];
        if (data is List) {
          rawList = data;
        } else if (data is Map) {
          for (final v in data.values) {
            if (v is List) {
              rawList = v;
              break;
            }
          }
        }
      }
      final parsed = rawList
          .map((e) => PrerequisiteTypeOption.fromJson(_toMap(e)))
          .where((e) => e.value > 0 && e.label.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) return parsed;
    } catch (_) {}
    return PrerequisiteTypeOption.fallbackDefaults;
  }

  Future<List<PrerequisiteCourseItem>> _fetchPrerequisitesByType(
    UniversityProfile school,
    int typeValue,
  ) async {
    final url = school.fullApiUrl(TnutConfig.prerequisitesPath);
    final res = await _dio.post<dynamic>(
      url,
      data: {
        'loai_tien_quyet': typeValue,
        'additional': {
          'paging': {'limit': 500, 'page': 1},
          'ordering': [
            {'name': null, 'order_type': null},
          ],
        },
      },
    );
    final root = _toMap(res.data);
    final data = _toMap(root['data']);
    final raw = data['ds_mon_tien_quyet'];
    if (raw is! List) return const [];
    return raw
        .map((e) => PrerequisiteCourseItem.fromJson(_toMap(e)))
        .where((e) =>
            e.registerCode.isNotEmpty ||
            e.registerName.isNotEmpty ||
            e.requiredCode.isNotEmpty)
        .toList();
  }

  Future<List<PrerequisiteTabBundle>> fetchPrerequisiteBundles(
    UniversityProfile school, {
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const [
        PrerequisiteTabBundle(
          type: PrerequisiteTypeOption(value: 1, label: 'Tiên quyết'),
          items: [],
        ),
        PrerequisiteTabBundle(
          type: PrerequisiteTypeOption(value: 2, label: 'Học trước'),
          items: [
            PrerequisiteCourseItem(
              registerCode: 'B206BC2',
              registerName: 'Bóng chuyền 2',
              requiredCode: 'B103BC1',
              requiredName: 'Bóng chuyền 1',
            ),
            PrerequisiteCourseItem(
              registerCode: 'B206BD2',
              registerName: 'Bóng đá 2',
              requiredCode: 'B103BD1',
              requiredName: 'Bóng đá 1',
            ),
          ],
        ),
        PrerequisiteTabBundle(
          type: PrerequisiteTypeOption(value: 3, label: 'Song hành'),
          items: [
            PrerequisiteCourseItem(
              registerCode: 'FIM314',
              registerName: 'Thực tập trắc địa',
              requiredCode: 'FIM315',
              requiredName: 'Trắc địa',
            ),
          ],
        ),
      ];
    }

    final types = await _fetchPrerequisiteTypes(school);
    final results = await Future.wait<PrerequisiteTabBundle>(
      types.map((t) async {
        try {
          final items = await _fetchPrerequisitesByType(school, t.value);
          return PrerequisiteTabBundle(type: t, items: items);
        } catch (_) {
          return PrerequisiteTabBundle(type: t, items: const []);
        }
      }),
    );
    return results;
  }

  Future<GraduationReviewResponse> fetchGraduationReview(
    UniversityProfile school, {
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const GraduationReviewResponse(
        isPassed: false,
        message: 'Chưa có kết quả xét tốt nghiệp',
        totalItems: 0,
      );
    }
    final url = school.fullApiUrl(TnutConfig.graduationReviewPath);
    final res = await _dio.post<dynamic>(
      url,
      data: const {'is_tot_nghiep': true},
    );
    return GraduationReviewResponse.fromResponse(_toMap(res.data));
  }
}
