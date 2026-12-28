import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/data/extended_portal_repository.dart';
import 'package:tnut_student_app/features/portal/domain/portal_enroll_result.dart';

extension ExtendedPortalRepositoryEnrollExt on ExtendedPortalRepository {
  Future<PortalEnrollResult> enrollOrCancelCourse(
    UniversityProfile school, {
    required String classGroupId,
    required String courseCode,
    required bool isCancel,
    Map<String, dynamic>? extraFilter,
  }) async {
    // Đổi `client` bên dưới nếu field trong ExtendedPortalRepository có tên khác.
    final apiClient = (this as dynamic).client as TnutApiClient;
    final url = school.fullApiUrl('/dkmh/w-xulydkmhsinhvien');

    Future<Response<dynamic>> sendOnce() {
      final payload = <String, dynamic>{
        'is_huy': isCancel,
        'action': isCancel ? 'huy' : 'dang_ky',
        'id_to_hoc': classGroupId,
        'ma_mon': courseCode,
        if (extraFilter != null) ...extraFilter,
      };
      return apiClient.postJson(url, payload);
    }

    Response<dynamic> res;
    try {
      res = await sendOnce();
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }

    if (TnutApiClient.looksLikeSessionExpired(res.data)) {
      final relogged = await apiClient.reLoginAndRetry();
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

    final map = _asMap(res.data);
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

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return raw.map((k, v) => MapEntry('$k', v));
    return const <String, dynamic>{};
  }
}
