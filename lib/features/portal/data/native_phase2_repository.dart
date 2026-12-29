import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase2_models.dart';

class NativePhase2Repository {
  // Gửi ý kiến
  static const String feedbackCategoriesPath = '/web/w-locdsphanloaiykien';
  static const String feedbackListPath = '/web/w-locdsykien';
  static const String feedbackSavePath = '/web/w-luuykien';
  static const String feedbackMarkReadPath = '/web/w-luudadocykien';

  // Đăng ký nguyện vọng
  static const String wishlistOptionsPath = '/dkmh/w-locdsmonnguyenvong';
  static const String wishlistRegisteredPath =
      '/dkmh/w-locdsmonnguyenvongdadangky';
  static const String wishlistSavePath = '/dkmh/w-luumonnguyenvong';
  static const String wishlistDeletePath = '/dkmh/w-xoamonnguyenvong';

  // Rút môn học
  static const String withdrawListPath = '/dkmh/w-locdskqchuarutmhsinhvien';
  static const String withdrawDirectPath = '/dkmh/w-xulyrutmonhoc';
  static const String withdrawSendMailOtpPath =
      '/dkmh/w-guimailsvxacnhanrutmonhoc';
  static const String withdrawConfirmMailOtpPath =
      '/dkmh/w-xacnhanrutmonhocquamail';

  final Dio _dio;

  NativePhase2Repository({required Dio dio}) : _dio = dio;

  Map<String, dynamic> _toMap(dynamic raw) {
    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return const {};
      }
    }
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry('$k', v));
    }
    return const {};
  }

  int _statusCodeOf(Map<String, dynamic> body) {
    return NativePhase2Parsers.toInt(body['code'], fallback: 200);
  }

  String _messageOf(Map<String, dynamic> body, String fallback) {
    final msg = NativePhase2Parsers.str(body['message'] ?? body['error']);
    return msg.isNotEmpty ? msg : fallback;
  }

  String _isoLocalNow() {
    final now = DateTime.now();
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${now.year}-${p2(now.month)}-${p2(now.day)}'
        'T${p2(now.hour)}:${p2(now.minute)}:${p2(now.second)}';
  }

  // ======================= 1. GỬI Ý KIẾN =======================

  Future<FeedbackBundle> fetchFeedbackBundle(
    UniversityProfile school, {
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const FeedbackBundle(
        categories: [
          FeedbackCategory(id: '1', name: 'Đào tạo & Tín chỉ'),
          FeedbackCategory(id: '2', name: 'Học phí & Công tác SV'),
        ],
        items: [
          FeedbackItem(
            id: 'demo_fb_1',
            categoryId: '1',
            categoryName: 'Đào tạo & Tín chỉ',
            subject: 'Hỏi về lịch đăng ký học phần kỳ tới',
            content: 'Em xin hỏi thời gian mở cổng đăng ký học phần kỳ 2 ạ.',
            replyContent:
                'Chào em, phòng Đào tạo sẽ đăng thông báo chính thức trước 1 tuần trên cổng sinh viên.',
            sentDate: '2026-12-20T09:15:00',
            replyDate: '2026-12-21T14:30:00',
            senderName: 'Sinh viên TNUT (Mẫu)',
            isReplied: true,
            isReadByUser: true,
          ),
        ],
      );
    }

    try {
      final results = await Future.wait<Response<dynamic>>([
        _dio.post<dynamic>(
          school.fullApiUrl(feedbackCategoriesPath),
          data: const {
            'filter': {'id': null},
            'additional': {
              'paging': {'limit': 100, 'page': 1},
              'ordering': [
                {'name': null, 'order_type': null},
              ],
            },
          },
        ),
        _dio.post<dynamic>(
          school.fullApiUrl(feedbackListPath),
          data: const {
            'filter': {
              'id': null,
              'is_noi_dung_tra_loi': true,
              'id_phan_loai': null,
              'is_tra_loi': null,
            },
            'additional': {
              'paging': {'limit': 100, 'page': 1},
              'ordering': [
                {'name': 'ngay_gui', 'order_type': 1},
              ],
            },
          },
        ),
      ]);

      final catBody = _toMap(results[0].data);
      final catData = NativePhase2Parsers.toMap(catBody['data']);
      final categories = NativePhase2Parsers.toMapList(catData['ds_phan_loai'])
          .map(FeedbackCategory.fromJson)
          .where((e) => e.name.isNotEmpty)
          .toList();

      final listBody = _toMap(results[1].data);
      final listData = NativePhase2Parsers.toMap(listBody['data']);
      final items = NativePhase2Parsers.toMapList(listData['ds_y_kien'])
          .map(FeedbackItem.fromJson)
          .toList()
        ..sort((a, b) => b.sentDate.compareTo(a.sentDate));

      return FeedbackBundle(categories: categories, items: items);
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<void> submitFeedback(
    UniversityProfile school, {
    required String? categoryId,
    required String subject,
    required String content,
    required String studentId,
    required String fullName,
    bool isDemo = false,
  }) async {
    if (isDemo) return;
    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(feedbackSavePath),
        data: {
          'filter': {
            'id_phan_loai':
                (categoryId == null || categoryId.isEmpty) ? null : categoryId,
            'chu_de': subject.trim(),
            'noi_dung': content.trim(),
            'ma_nguoi_gui': studentId.trim(),
            'ten_nguoi_gui': fullName.trim(),
            'ngay_gui': _isoLocalNow(),
            'is_noi_dung_tra_loi': true,
            'is_danh_sach': true,
          },
          'additional': {
            'paging': {'limit': 100, 'page': 1},
            'ordering': [
              {'name': 'ngay_gui', 'order_type': 1},
            ],
          },
        },
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Không thể gửi ý kiến. Vui lòng kiểm tra lại.'),
        );
      }
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<void> markFeedbackRead(
    UniversityProfile school, {
    required String feedbackId,
    bool isDemo = false,
  }) async {
    if (isDemo || feedbackId.trim().isEmpty) return;
    try {
      await _dio.post<dynamic>(
        school.fullApiUrl(feedbackMarkReadPath),
        data: {
          'filter': {'id': feedbackId},
          'additional': {
            'paging': {'limit': 100, 'page': 1},
            'ordering': [
              {'name': null, 'order_type': null},
            ],
          },
        },
      );
    } catch (_) {
      // Đánh dấu đã đọc không chặn UI nếu thất bại
    }
  }

  // ======================= 2. ĐK NGUYỆN VỌNG =======================

  Future<WishlistBundle> fetchWishlistBundle(
    UniversityProfile school, {
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const WishlistBundle(
        isOpen: true,
        mustPickGroup: false,
        checkCurriculum: false,
        courses: [
          WishlistCourseOption(
            maMon: 'IT301',
            tenMon: 'Lập trình di động nâng cao',
            isCtdt: true,
          ),
          WishlistCourseOption(
            maMon: 'EE205',
            tenMon: 'Hệ thống nhúng',
            isCtdt: true,
          ),
        ],
        groups: [],
        registered: [
          WishlistRegisteredItem(
            id: 'demo_nv_1',
            hocKy: '20262',
            maMon: 'IT301',
            tenMon: 'Lập trình di động nâng cao',
            nhomTo: '',
            lyDo: 'Xin mở thêm lớp học kỳ 2',
            ngayYeuCau: '2026-12-22T10:00:00',
            trangThai: 'Đang chờ duyệt',
            canDelete: true,
          ),
        ],
      );
    }

    try {
      final results = await Future.wait<Response<dynamic>>([
        _dio.post<dynamic>(
          school.fullApiUrl(wishlistOptionsPath),
          data: const {
            'is_CVHT': false,
            'additional': {
              'paging': {'limit': 500, 'page': 1},
              'ordering': [
                {'name': '', 'order_type': ''},
              ],
            },
          },
        ),
        _dio.post<dynamic>(
          school.fullApiUrl(wishlistRegisteredPath),
          data: const <String, dynamic>{},
        ),
      ]);

      final optBody = _toMap(results[0].data);
      final optData = NativePhase2Parsers.toMap(optBody['data']);
      final courses = NativePhase2Parsers.toMapList(optData['ds_mon_hoc'])
          .map(WishlistCourseOption.fromJson)
          .where((e) => e.maMon.isNotEmpty)
          .toList()
        ..sort((a, b) => a.tenMon.compareTo(b.tenMon));

      final groups = NativePhase2Parsers.toMapList(optData['ds_nhom_to'])
          .map(WishlistGroupOption.fromJson)
          .where((e) => e.idToHoc.isNotEmpty)
          .toList();

      final mustPickGroup = NativePhase2Parsers.toBool(
        optBody['is_bb_chon_nhomto'] ?? optData['is_bb_chon_nhomto'],
      );

      final regBody = _toMap(results[1].data);
      final regData = NativePhase2Parsers.toMap(regBody['data']);
      final isOpen = NativePhase2Parsers.toBool(
        regData['is_trong_thoi_gian_dang_ky'],
      );
      final checkCtdt = NativePhase2Parsers.toBool(
        regData['is_kiem_tra_ctdt'],
      );
      final registered =
          NativePhase2Parsers.toMapList(regData['ds_mon_nguyen_vong_dk'])
              .map(WishlistRegisteredItem.fromJson)
              .toList();

      final msg = !isOpen
          ? 'Hiện đang ngoài thời gian đăng ký môn nguyện vọng.'
          : NativePhase2Parsers.str(regBody['message']);

      return WishlistBundle(
        isOpen: isOpen,
        mustPickGroup: mustPickGroup,
        checkCurriculum: checkCtdt,
        courses: courses,
        groups: groups,
        registered: registered,
        noticeMessage: msg,
      );
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<void> saveWishlist(
    UniversityProfile school, {
    required String maMonHoc,
    String idToHoc = '',
    String lyDo = '',
    bool isDemo = false,
  }) async {
    if (isDemo) return;
    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(wishlistSavePath),
        data: {
          'ma_mon_hoc': maMonHoc.trim(),
          'id_to_hoc': idToHoc.trim(),
          'ly_do': lyDo.trim(),
          'ds_thu_tiet': const [],
        },
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Không thể lưu đăng ký nguyện vọng.'),
        );
      }
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<void> deleteWishlist(
    UniversityProfile school, {
    required String idMonNguyenVong,
    bool isDemo = false,
  }) async {
    if (isDemo) return;
    try {
      final res = await _dio.post<dynamic>(
        '${school.fullApiUrl(wishlistDeletePath)}?IDMonNguyenVong=${Uri.encodeQueryComponent(idMonNguyenVong)}',
        data: const <String, dynamic>{},
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Không thể xóa môn nguyện vọng này.'),
        );
      }
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  // ======================= 3. RÚT MÔN HỌC =======================

  Future<WithdrawalBundle> fetchWithdrawalBundle(
    UniversityProfile school, {
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const WithdrawalBundle(
        minCredits: 12,
        requireEmailOtp: true,
        items: [
          WithdrawableCourseItem(
            idKqdk: 'demo_kq_1',
            idToHoc: 'demo_th_1',
            idMon: 'B103BK1',
            maMon: 'B103BK1',
            tenMon: 'Pickleball 1',
            nhomTo: '62KC4',
            soTinChi: 1,
            lop: 'K62TĐ-CTM.K01',
            ngayDangKy: '2026-12-01T08:00:00',
            trangThai: 'Đã đăng ký',
            isWithdrawn: false,
            enableDelete: true,
            soTienNo: 0,
          ),
        ],
      );
    }

    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(withdrawListPath),
        data: const <String, dynamic>{},
      );
      final body = _toMap(res.data);
      final code = _statusCodeOf(body);
      final resultFlag = body['result'] == null
          ? true
          : NativePhase2Parsers.toBool(body['result']);
      final data = NativePhase2Parsers.toMap(body['data']);

      if (code != 200 || !resultFlag) {
        return WithdrawalBundle(
          minCredits: 0,
          requireEmailOtp: false,
          items: const [],
          isPeriodClosed: true,
          serverMessage: _messageOf(
            body,
            'Hiện đang ngoài thời gian rút môn học.',
          ),
        );
      }

      final items = NativePhase2Parsers.toMapList(data['ds_kqdkmh'])
          .map(WithdrawableCourseItem.fromJson)
          .where((e) => e.ngayDangKy.isNotEmpty && e.idToHoc.isNotEmpty)
          .toList()
        ..sort((a, b) => a.ngayDangKy.compareTo(b.ngayDangKy));

      return WithdrawalBundle(
        minCredits: NativePhase2Parsers.toDouble(data['so_tin_chi_min']),
        requireEmailOtp: NativePhase2Parsers.toBool(data['is_gui_mail_rut_mh']),
        items: items,
        serverMessage: NativePhase2Parsers.str(body['message']),
      );
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<String> sendWithdrawEmailOtp(
    UniversityProfile school, {
    required String idKqdk,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return 'Đã gửi mã xác nhận (mẫu) tới email sinh viên.';
    }
    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(withdrawSendMailOtpPath),
        data: {'idkqdk': idKqdk},
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Không thể gửi email xác nhận rút môn học.'),
        );
      }
      return _messageOf(
        body,
        'Đã gửi mã xác nhận về email sinh viên. Vui lòng kiểm tra hộp thư.',
      );
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<String> confirmWithdrawWithEmailOtp(
    UniversityProfile school, {
    required String idKqdk,
    required String otpCode,
    bool isDemo = false,
  }) async {
    if (isDemo) return 'Rút môn học thành công (mẫu).';
    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(withdrawConfirmMailOtpPath),
        data: {
          'idkqdk': idKqdk,
          'chuoi_ma_hoa': otpCode.trim(),
        },
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Mã xác nhận không đúng hoặc đã hết hạn.'),
        );
      }
      return _messageOf(body, 'Đã xác nhận rút môn học thành công.');
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<String> withdrawCourseDirect(
    UniversityProfile school, {
    required String idKqdk,
    required String idMon,
    bool isDemo = false,
  }) async {
    if (isDemo) return 'Rút môn học thành công (mẫu).';
    try {
      final res = await _dio.post<dynamic>(
        school.fullApiUrl(withdrawDirectPath),
        data: {
          'ds_id_kqdk': [idKqdk],
          'ds_id_mh': [idMon],
        },
      );
      final body = _toMap(res.data);
      if (_statusCodeOf(body) != 200) {
        throw TnutException(
          _messageOf(body, 'Không thể rút môn học này.'),
        );
      }
      return _messageOf(body, 'Đã rút môn học thành công.');
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }
}
