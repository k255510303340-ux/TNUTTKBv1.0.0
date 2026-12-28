import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/features/portal/domain/portal_enroll_result.dart';

class ExtendedPortalRepository {
  final Dio _dio;
  final Dio _externalDio;

  ExtendedPortalRepository({
    required Dio dio,
    Dio? externalDio,
  })  : _dio = dio,
        _externalDio = externalDio ??
            Dio(
              BaseOptions(
                connectTimeout: TnutConfig.connectTimeout,
                receiveTimeout: TnutConfig.receiveTimeout,
                headers: const {'Accept': 'application/json'},
              ),
            );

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
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry(k.toString(), v));
    }
    return {};
  }

  List<dynamic> _toList(dynamic value) => value is List ? value : const [];
  String _requireUrl(UniversityProfile school, String moduleId) {
    final rawPath = school.endpoints.pathForModule(moduleId);
    final url = school.fullApiUrl(rawPath);
    if (url.isEmpty) {
      throw StateError('Chưa cấu hình endpoint cho mô-đun "$moduleId".');
    }
    return url;
  }

  Future<EduBillSummary> fetchEduBill(UniversityProfile school) async {
    final url = _requireUrl(school, 'receipts');
    final res = await _dio.post<dynamic>(url, data: const <String, dynamic>{});
    return EduBillSummary.fromResponse(_toMap(res.data));
  }

  Future<PortalNoticeFeed> fetchNotices(
    UniversityProfile school, {
    int page = 1,
    int limit = 10,
    bool includePublic = true,
  }) async {
    final futures = <Future<PortalNoticeFeed?>>[
      _fetchPersonalNotices(school, page: page, limit: limit),
      if (includePublic) _fetchPublicNotices(school, page: page, limit: limit),
    ];
    final results = await Future.wait<PortalNoticeFeed?>(futures);

    final personalFeed = results[0];
    final publicFeed = results.length > 1 ? results[1] : null;

    final merged = <PortalNotice>[];
    final seen = <String>{};
    for (final item in [
      ...(personalFeed?.items ?? const <PortalNotice>[]),
      ...(publicFeed?.items ?? const <PortalNotice>[]),
    ]) {
      final key = item.id.isNotEmpty ? item.id : '${item.title}|${item.sentAt}';
      if (seen.add(key)) {
        merged.add(item);
      }
    }
    merged.sort((a, b) {
      final da = a.sentAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.sentAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    return PortalNoticeFeed(
      totalItems: merged.length,
      totalPages: personalFeed?.totalPages ?? publicFeed?.totalPages ?? 1,
      unreadCount: personalFeed?.unreadCount ?? 0,
      items: merged,
    );
  }

  Future<PortalNoticeFeed?> _fetchPersonalNotices(
    UniversityProfile school, {
    required int page,
    required int limit,
  }) async {
    final personalPath = school.endpoints.pathForModule('news').trim();
    if (personalPath.isEmpty) return null;
    try {
      final url = school.fullApiUrl(personalPath);
      final res = await _dio
          .post<dynamic>(
            url,
            data: {
              'filter': {
                'id': null,
                'is_noi_dung': true,
                'is_web': true,
              },
              'additional': {
                'paging': {'limit': limit, 'page': page},
                'ordering': [
                  {'name': 'ngay_gui', 'order_type': 1},
                ],
              },
            },
            options: Options(
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
            ),
          )
          .timeout(const Duration(seconds: 22));
      final root = _toMap(res.data);
      final feed = PortalNoticeFeed.fromResponse(root);
      debugPrint(
        '[Notices] personal status=${res.statusCode} keys=${_toMap(root['data']).keys.toList()} items=${feed.items.length}',
      );
      return feed;
    } catch (e) {
      debugPrint('[Notices] personal error: $e');
      return null;
    }
  }

  Future<PortalNoticeFeed?> _fetchPublicNotices(
    UniversityProfile school, {
    required int page,
    required int limit,
  }) async {
    final publicUrl = school.fullApiUrl(TnutConfig.publicNewsPath);
    if (publicUrl.isEmpty) return null;

    Future<PortalNoticeFeed?> request(String? symbol) async {
      final res = await _dio
          .post<dynamic>(
            publicUrl,
            data: {
              'filter': {
                if (symbol != null) 'ky_hieu': symbol,
                'is_hien_thi': true,
                'is_hinh_dai_dien': false,
              },
              'additional': {
                'paging': {'limit': limit, 'page': page},
                'ordering': [
                  {'name': 'do_uu_tien', 'order_type': 1},
                  {'name': 'ngay_dang_tin', 'order_type': 1},
                ],
              },
            },
            options: Options(
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
            ),
          )
          .timeout(const Duration(seconds: 22));
      final decodedRoot = _toMap(res.data);
      final dataMap = _toMap(decodedRoot['data']);
      final rawList = _toList(dataMap['ds_bai_viet']).isNotEmpty
          ? _toList(dataMap['ds_bai_viet'])
          : (_toList(dataMap['ds_tin_tuc']).isNotEmpty
              ? _toList(dataMap['ds_tin_tuc'])
              : _toList(dataMap['ds_thong_bao']));
      if (rawList.isNotEmpty) {
        final first = _toMap(rawList.first);
        final preview = <String, dynamic>{
          for (final entry in first.entries)
            entry.key: entry.key == 'noi_dung'
                ? '<len=${entry.value?.toString().length ?? 0}>'
                : entry.value,
        };
        debugPrint('[Notices] first article keys=${first.keys.toList()}');
        debugPrint('[Notices] first article preview=$preview');
      }
      final parsed = parsePublicArticlesAsNoticeFeed(decodedRoot);
      debugPrint(
        '[Notices] public(ky_hieu=$symbol) status=${res.statusCode} keys=${dataMap.keys.toList()} items=${parsed.items.length}',
      );
      return parsed;
    }

    try {
      final first = await request('tb');
      if (first != null && first.items.isNotEmpty) {
        return first;
      }
      return await request(null);
    } catch (e) {
      debugPrint('[Notices] public error: $e');
      return null;
    }
  }

  Future<StudentProfileInfo> fetchStudentProfile(
    UniversityProfile school,
  ) async {
    final primaryUrl = _requireUrl(school, 'profile');
    try {
      final res = await _dio.post<dynamic>(
        primaryUrl,
        data: const <String, dynamic>{},
      );
      final profile = StudentProfileInfo.fromResponse(_toMap(res.data));
      if (!profile.isEmpty) {
        return profile;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode != 404 && e.response?.statusCode != 405) {
        rethrow;
      }
    }

    final fallbackUrl = school.fullApiUrl('/sms/w-locsinhvieninfo');
    if (fallbackUrl.isNotEmpty && fallbackUrl != primaryUrl) {
      final res = await _dio.post<dynamic>(
        fallbackUrl,
        data: const <String, dynamic>{},
      );
      return StudentProfileInfo.fromResponse(_toMap(res.data));
    }

    return const StudentProfileInfo();
  }

  Future<AcademicSummaryResponse> fetchAcademicSummary(
    UniversityProfile school, {
    required int hocKy,
  }) async {
    final url = _requireUrl(school, 'academic_summary');
    final res = await _dio.post<dynamic>(
      url,
      data: {'hoc_ky': hocKy},
    );
    return AcademicSummaryResponse.fromResponse(_toMap(res.data));
  }

  /// loaiChuongTrinh: 1 = Kế hoạch, 2 = Thực hiện.
  Future<CurriculumResponse> fetchCurriculum(
    UniversityProfile school, {
    int loaiChuongTrinh = 1,
  }) async {
    final url = _requireUrl(school, 'curriculum');
    final res = await _dio.post<dynamic>(
      url,
      data: {
        'filter': {
          'loai_chuong_trinh_dao_tao': loaiChuongTrinh,
        },
        'additional': {
          'paging': {'limit': 500, 'page': 1},
          'ordering': [
            {'name': null, 'order_type': null},
          ],
        },
      },
    );
    return CurriculumResponse.fromResponse(
      _toMap(res.data),
      planType: loaiChuongTrinh,
    );
  }

  Future<RegistrationResultResponse> fetchRegistrationResults(
    UniversityProfile school,
  ) async {
    final url = _requireUrl(school, 'registration');
    final res = await _dio.post<dynamic>(
      url,
      data: const {'is_CVHT': false, 'is_Clear': false},
    );
    return RegistrationResultResponse.fromResponse(_toMap(res.data));
  }

  Future<OpenCoursesResponse> fetchOpenCourses(
    UniversityProfile school,
  ) async {
    final url = school.fullApiUrl(TnutConfig.registrationOpenCoursesPath);
    if (url.isEmpty) {
      return const OpenCoursesResponse(items: []);
    }
    try {
      final res = await _dio.post<dynamic>(
        url,
        data: const {
          'is_CVHT': false,
          'additional': {
            'paging': {'limit': 99999, 'page': 1},
            'ordering': [
              {'name': '', 'order_type': ''},
            ],
          },
        },
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      return OpenCoursesResponse.fromResponse(_toMap(res.data));
    } on DioException catch (e) {
      final errMap = _toMap(e.response?.data);
      if (errMap.isNotEmpty) {
        return OpenCoursesResponse.fromResponse(errMap);
      }
      rethrow;
    }
  }

  Future<List<SurveySemesterItem>> fetchSurveySemesters(
    UniversityProfile school,
  ) async {
    final url = _requireUrl(school, 'survey_semesters');
    final res = await _dio.post<dynamic>(
      url,
      data: const {
        'filter': {'is_tieng_anh': null},
        'additional': {
          'paging': {'limit': 100, 'page': 1},
          'ordering': [
            {'name': 'hoc_ky', 'order_type': 1},
          ],
        },
      },
    );
    final data = _toMap(_toMap(res.data)['data']);
    final list = data['ds_hoc_ky'];
    if (list is! List) {
      return const [];
    }
    return list.map((e) => SurveySemesterItem.fromJson(_toMap(e))).toList();
  }

  Future<SurveyFormResponse> fetchSurveyForms(
    UniversityProfile school, {
    required int hocKy,
  }) async {
    final url = _requireUrl(school, 'survey');
    try {
      final res = await _dio.post<dynamic>(
        url,
        data: {
          'filter': {
            'hoc_ky': hocKy,
            'is_english': false,
            'ma_form_danh_gia': null,
            'ten_form_danh_gia': null,
          },
          'additional': {
            'paging': {'limit': 99999, 'page': 1},
            'ordering': [
              {'name': null, 'order_type': null},
            ],
          },
        },
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      return SurveyFormResponse.fromResponse(_toMap(res.data));
    } on DioException catch (e) {
      final errMap = _toMap(e.response?.data);
      if (errMap.isNotEmpty) {
        return SurveyFormResponse.fromResponse(errMap);
      }
      rethrow;
    }
  }

  Future<AttendanceResponse> fetchAttendance(
    UniversityProfile school, {
    required int nhhk,
  }) async {
    final baseUrl = _requireUrl(school, 'attendance');
    final uri = Uri.parse(baseUrl).replace(queryParameters: {'nhhk': '$nhhk'});
    final res = await _dio.post<dynamic>(
      uri.toString(),
      data: {'nhhk': nhhk},
    );
    return AttendanceResponse.fromResponse(_toMap(res.data));
  }

  /// Máy chủ riêng ngoaikhoaadmin.tnut.edu.vn: thử GET trước, 405 thì gọi POST.
  Future<List<ExternalTrainingItem>> fetchExternalTrainingPages(
    UniversityProfile school,
  ) async {
    final url = _requireUrl(school, 'training_points');
    try {
      final res = await _externalDio.get<dynamic>(url);
      return ExternalTrainingItem.listFromDynamic(_decodeDynamic(res.data));
    } on DioException catch (e) {
      if (e.response?.statusCode == 405) {
        final res = await _externalDio.post<dynamic>(
          url,
          data: const <String, dynamic>{},
        );
        return ExternalTrainingItem.listFromDynamic(_decodeDynamic(res.data));
      }
      rethrow;
    }
  }
}

Future<PortalEnrollResult> enrollOrCancelCourse(
  UniversityProfile school, {
  required TnutApiClient client,
  required String classGroupId,
  required String courseCode,
  required bool isCancel,
  Map<String, dynamic>? extraFilter,
}) async {
  final url = school.fullApiUrl('/dkmh/w-xulydkmhsinhvien');

  Future<Response<dynamic>> sendOnce() {
    final payload = <String, dynamic>{
      'is_huy': isCancel,
      'action': isCancel ? 'huy' : 'dang_ky',
      'id_to_hoc': classGroupId,
      'ma_mon': courseCode,
      if (extraFilter != null) ...extraFilter,
    };
    return client.postJson(url, payload);
  }

  Response<dynamic> res;
  try {
    res = await sendOnce();
  } on DioException catch (e) {
    throw TnutException.fromDio(e);
  }

  if (TnutApiClient.looksLikeSessionExpired(res.data)) {
    final relogged = await client.reLoginAndRetry();
    if (relogged) {
      try {
        res = await sendOnce();
      } on DioException catch (e) {
        throw TnutException.fromDio(e);
      }
    } else {
      return const PortalEnrollResult(
        success: false,
        message: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        code: '401',
      );
    }
  }

  final map = _toMap(res.data);
  final code = '${map['code'] ?? map['status'] ?? ''}';
  final rawMsg =
      (map['message'] ?? map['msg'] ?? map['error'] ?? '').toString().trim();

  final isSuccess = map['success'] == true ||
      map['is_thanh_cong'] == true ||
      code == '200' ||
      code == '1' ||
      (rawMsg.isEmpty && res.statusCode == 200);

  return PortalEnrollResult(
    success: isSuccess,
    code: code.isEmpty ? null : code,
    rawData: map['data'] ?? res.data,
    message: rawMsg.isNotEmpty
        ? rawMsg
        : (isSuccess
            ? (isCancel
                ? 'Hủy học phần thành công.'
                : 'Đăng ký học phần thành công.')
            : (isCancel
                ? 'Hủy học phần thất bại.'
                : 'Đăng ký học phần thất bại.')),
  );
}

Map<String, dynamic> _toMap(dynamic raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry('$k', v));
  }
  return const <String, dynamic>{};
}
