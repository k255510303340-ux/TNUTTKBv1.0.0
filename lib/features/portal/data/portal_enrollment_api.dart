import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/domain/portal_enroll_result.dart';

class PortalEnrollmentApi {
  final TnutApiClient client;

  const PortalEnrollmentApi({required this.client});

  Future<PortalEnrollResult> enrollOrCancelCourse(
    UniversityProfile school, {
    required String classGroupId,
    required String courseCode,
    required bool isCancel,
    Map<String, dynamic>? extraFilter,
  }) async {
    final url = school.fullApiUrl('/dkmh/w-xulydkmhsinhvien');

    Future<Response<dynamic>> sendOnce() {
      final filter = <String, dynamic>{
        'id_to_hoc': classGroupId,
        'is_checked': !isCancel,
        'sv_nganh': 1,
        if (extraFilter != null) ...extraFilter,
      };
      return client.postJson(url, {'filter': filter});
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
    final data = _toMap(map['data']);
    final topMsg = _stripHtml(
      '${map['message'] ?? map['msg'] ?? map['error'] ?? ''}',
    );
    final dataError = _stripHtml(
      '${data['thong_bao_loi'] ?? data['message'] ?? ''}',
    );
    final codeOk = code == '200' || (code.isEmpty && res.statusCode == 200);

    if (codeOk && data['is_choose'] == true) {
      return PortalEnrollResult(
        success: false,
        requiresConfirmation: true,
        code: code.isEmpty ? null : code,
        rawData: data,
        message: topMsg.isNotEmpty
            ? topMsg
            : (dataError.isNotEmpty
                ? dataError
                : 'Môn học cần xác nhận thêm trên cổng web.'),
      );
    }

    final isSuccess = codeOk &&
        (data.isNotEmpty
            ? data['is_thanh_cong'] == true
            : (map['is_thanh_cong'] == true || map['success'] == true));

    final fallbackMsg = isSuccess
        ? (isCancel
            ? 'Hủy học phần thành công.'
            : 'Đăng ký học phần thành công.')
        : (isCancel
            ? 'Hủy học phần thất bại.'
            : 'Đăng ký học phần thất bại.');

    return PortalEnrollResult(
      success: isSuccess,
      code: code.isEmpty ? null : code,
      rawData: data.isNotEmpty ? data : res.data,
      message: isSuccess
          ? (topMsg.isNotEmpty ? topMsg : fallbackMsg)
          : (dataError.isNotEmpty
              ? dataError
              : (topMsg.isNotEmpty ? topMsg : fallbackMsg)),
    );
  }

  String _stripHtml(String raw) {
    return raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Map<String, dynamic> _toMap(dynamic raw) {
    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return const <String, dynamic>{};
      }
    }
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry('$k', v));
    }
    return const <String, dynamic>{};
  }
}
