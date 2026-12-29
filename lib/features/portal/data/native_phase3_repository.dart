import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase3_models.dart';

class NativePhase3Repository {
  // Giấy chứng nhận (GCN & Bảng điểm SV)
  static const String gcnCheckWindowPath = '/sms/w-kiemtradkgcn';
  static const String gcnCategoriesPath = '/sms/w-locdsdanhmucgcn';
  static const String gcnRegisteredListPath = '/sms/w-locdssvdkgcn';
  static const String gcnSavePath = '/sms/w-savesvdkgcn';
  static const String gcnDeletePath = '/sms/w-xoagiaycn';
  static const String gcnPrintPath = '/report/w-ingiaycnsv';
  static const String gcnGuideFilePath = '/sms/w-filehuongdangcn';

  // Ký túc xá (KTX)
  static const String ktxCheckStatusPath = '/mds/w-kiemtrasinhviendangluutru';
  static const String ktxLookupPath = '/mds/w-locthongtindanhmucktx';
  static const String ktxSearchRoomsPath = '/mds/w-locthongtinphongdayphong';
  static const String ktxSubmitPath = '/mds/w-themdondangkyluutru';
  static const String ktxOrdersPath = '/mds/w-locdsdondangkytheomadoituong';
  static const String ktxDeleteOrderPath = '/mds/w-xoadonktx';
  static const String ktxExtendPath = '/mds/w-giahanktx';

  final Dio _dio;

  NativePhase3Repository({required Dio dio}) : _dio = dio;

  Map<String, dynamic> _toMap(dynamic raw) {
    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return const {};
      }
    }
    return NativePhase3Parsers.asMap(decoded);
  }

  int _statusCodeOf(Map<String, dynamic> body) {
    return NativePhase3Parsers.toInt(body['code'], fallback: 200);
  }

  String _messageOf(Map<String, dynamic> body, String fallback) {
    final msg = NativePhase3Parsers.stripHtml(
      body['message'] ?? body['error'],
    );
    return msg.isNotEmpty ? msg : fallback;
  }

  Future<Response<dynamic>> _postRaw(
    String url, {
    dynamic data = '',
  }) async {
    try {
      return await _dio.post<dynamic>(
        url,
        data: data,
        options: Options(
          validateStatus: (status) => status != null && status < 500,
        ),
      );
    } on DioException catch (e) {
      throw TnutException.fromDio(e);
    }
  }

  Future<CertificateBundle> fetchCertificateBundle(
    UniversityProfile school, {
    int loaiGcn = 0,
    bool allSemesters = false,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return CertificateBundle(
        loaiGcn: loaiGcn,
        allSemesters: allSemesters,
        semesterLabel: 'Học kỳ 2 - Năm học 2026-2027',
        requireReason: true,
        showPrintButton: true,
        showProcessingUnit: true,
        categories: const [
          CertificateCategory(
            id: 'demo_gcn_1',
            code: 'XNSV',
            name: 'Giấy xác nhận sinh viên đang theo học',
            groupName: 'Xác nhận sinh viên',
            note: 'Nhận bản cứng tại phòng Công tác HSSV sau 1-2 ngày làm việc.',
            receivePlace: 'Phòng Công tác HSSV - Nhà A1',
          ),
          CertificateCategory(
            id: 'demo_gcn_2',
            code: 'VVSV',
            name: 'Giấy xác nhận vay vốn ngân hàng chính sách',
            groupName: 'Hỗ trợ sinh viên',
            note: 'Ghi rõ ngân hàng / địa phương nơi làm hồ sơ vay vốn.',
            receivePlace: 'Phòng Công tác HSSV - Nhà A1',
          ),
        ],
        requests: const [
          CertificateRequestItem(
            id: 'demo_req_1',
            categoryId: 'demo_gcn_1',
            name: 'Giấy xác nhận sinh viên đang theo học',
            certificateNumber: '128/GXN-TNUT',
            registeredAt: '28/12/2026',
            statusCode: 0,
            statusText: 'Chờ xử lý',
            reason: 'Bổ sung hồ sơ thực tập',
            processingUnit: 'Phòng Công tác HSSV',
            receivePlace: 'Phòng Công tác HSSV - Nhà A1',
          ),
        ],
      );
    }

    String blockedMessage = '';
    if (loaiGcn == 0) {
      final checkRes = await _postRaw(
        school.fullApiUrl(gcnCheckWindowPath),
        data: '',
      );
      final checkMap = _toMap(checkRes.data);
      final checkCode = _statusCodeOf(checkMap);
      final checkMsg = NativePhase3Parsers.stripHtml(checkMap['message']);
      if (checkCode == 200 && checkMsg.isNotEmpty) {
        final dgrlMsg = NativePhase3Parsers.stripHtml(
          checkMap['str_hoan_thanh_dgrl'],
        );
        blockedMessage = dgrlMsg.isNotEmpty ? dgrlMsg : checkMsg;
      } else if (checkCode != 200 && checkMsg.isNotEmpty) {
        blockedMessage = checkMsg;
      }
    }

    final listResFuture = _postRaw(
      school.fullApiUrl(gcnRegisteredListPath),
      data: {
        'filter': {
          'loai_gcn': loaiGcn,
          'is_tat_ca_hk': allSemesters,
        },
        'additional': {
          'paging': {'limit': 100, 'page': 1},
          'ordering': [
            {'name': null, 'order_type': null},
          ],
        },
      },
    );

    final catResFuture = blockedMessage.isNotEmpty
        ? Future<Response<dynamic>?>.value(null)
        : _postRaw(
            school.fullApiUrl(gcnCategoriesPath),
            data: {
              'filter': {'loai_gcn': loaiGcn},
              'additional': {
                'paging': {'limit': 200, 'page': 1},
                'ordering': [
                  {'name': null, 'order_type': null},
                ],
              },
            },
          );

    final listRes = await listResFuture;
    final catRes = await catResFuture;

    final listBody = _toMap(listRes.data);
    final listData = NativePhase3Parsers.asMap(listBody['data']);
    final rawRequests = NativePhase3Parsers.asList(listData['ds_XuLyCN']);
    final requests = rawRequests
        .map((e) => CertificateRequestItem.fromJson(NativePhase3Parsers.asMap(e)))
        .toList()
      ..sort((a, b) => b.registeredAt.compareTo(a.registeredAt));

    var requireReason = false;
    var hasOnlineFee = false;
    var categories = const <CertificateCategory>[];
    if (catRes != null) {
      final catBody = _toMap(catRes.data);
      final catData = NativePhase3Parsers.asMap(catBody['data']);
      requireReason = NativePhase3Parsers.toBool(
        catData['is_show_ghi_chu_GCN'],
      );
      hasOnlineFee = NativePhase3Parsers.toBool(
        catData['is_thu_phi_vang_lai'],
      );
      categories = NativePhase3Parsers.asList(catData['ds_GiayCN'])
          .map((e) => CertificateCategory.fromJson(NativePhase3Parsers.asMap(e)))
          .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
          .toList();
    }

    return CertificateBundle(
      loaiGcn: loaiGcn,
      allSemesters: allSemesters,
      semesterLabel: NativePhase3Parsers.str(listData['ten_nhhk_gcn']),
      blockedMessage: blockedMessage,
      requireReason: requireReason,
      hasOnlineFee: hasOnlineFee,
      showPrintButton: NativePhase3Parsers.toBool(listData['show_print_gcn']),
      showProcessingUnit: NativePhase3Parsers.toBool(
        listData['show_don_vi_xu_ly'],
      ),
      categories: categories,
      requests: requests,
    );
  }

  Future<String> submitCertificateRequest(
    UniversityProfile school, {
    required int loaiGcn,
    required CertificateCategory category,
    required String reason,
    int quantity = 1,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return 'Đã gửi yêu cầu "${category.name}" (chế độ Demo).';
    }

    final payload = <String, dynamic>{
      'loai_gcn': loaiGcn,
      'id_GiayCN': category.id,
      'id_GiayCN_SV': '',
      'id_bodem_gcn': null,
      'danh_gia_dich_vu': 0,
      'y_kien_nhan_xet': '',
      'dc_nhan_buudien': '',
      'ds_UpLoadAnhFileMinhChung': const <dynamic>[],
      'ds_thong_tin_bo_sung': '',
      'so_luong_dk': loaiGcn == 1 ? quantity : 0,
      'so_luong_bang_diem': loaiGcn == 1 ? quantity : 0,
      'ly_do_dk_gcn': reason.trim(),
      'filename_minh_chung': null,
      'file_minh_chung': '',
      'filename_thong_tin': null,
      'file_thong_tin': null,
      'filename_thong_tin_pdf': null,
      'file_thong_tin_pdf': null,
      'le_phi': category.fee,
      'filename_thanh_toan': null,
      'file_thanh_toan': '',
      'so_tien_de_nghi': 0,
      'ngan_hang': '',
      'chi_nhanh': '',
      'so_tai_khoan': '',
      'ten_chu_tai_khoan': '',
      'tu_hoc_ky': '',
      'den_hoc_ky': '',
    };

    final res = await _postRaw(
      school.fullApiUrl(gcnSavePath),
      data: payload,
    );
    final body = _toMap(res.data);
    final code = _statusCodeOf(body);
    if (code != 200) {
      throw Exception(
        _messageOf(body, 'Không lưu được yêu cầu giấy chứng nhận.'),
      );
    }
    return _messageOf(body, 'Đã gửi yêu cầu cấp giấy chứng nhận thành công.');
  }

  Future<String> deleteCertificateRequest(
    UniversityProfile school, {
    required String idGiayCnSv,
    bool isDemo = false,
  }) async {
    if (isDemo) return 'Đã xóa yêu cầu giấy chứng nhận (Demo).';

    final url =
        '${school.fullApiUrl(gcnDeletePath)}?IDGiayCN_SV=${Uri.encodeQueryComponent(idGiayCnSv)}';
    final res = await _postRaw(url, data: const <String, dynamic>{});
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Không xóa được yêu cầu giấy chứng nhận.'));
    }
    return _messageOf(body, 'Đã xóa yêu cầu giấy chứng nhận.');
  }

  Future<CertificateGuideFile> fetchGuideFile(
    UniversityProfile school, {
    required String maGiayCn,
    bool isDemo = false,
  }) async {
    if (isDemo || maGiayCn.isEmpty) {
      return const CertificateGuideFile(hasFile: false);
    }
    final res = await _postRaw(
      school.fullApiUrl(gcnGuideFilePath),
      data: {'ma_gcn': maGiayCn},
    );
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      return const CertificateGuideFile(hasFile: false);
    }
    final url = NativePhase3Parsers.str(body['URLFile']);
    final b64 = NativePhase3Parsers.str(body['FileBase64']);
    final hasFile =
        NativePhase3Parsers.toBool(body['isCoFile']) ||
        url.isNotEmpty ||
        b64.isNotEmpty;
    final name = url.isNotEmpty ? url.split('/').last : '$maGiayCn.pdf';
    return CertificateGuideFile(
      hasFile: hasFile,
      fileName: name,
      url: url,
      base64Data: b64,
    );
  }

  Future<({Uint8List? bytes, String? url})> fetchCertificatePdf(
    UniversityProfile school, {
    required String idGiayCnSv,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      throw Exception('Chế độ Demo không có tệp PDF thực tế.');
    }
    final url =
        '${school.fullApiUrl(gcnPrintPath)}?idgcnsv=${Uri.encodeQueryComponent(idGiayCnSv)}';
    final res = await _postRaw(url, data: '');
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Không tải được bản in giấy chứng nhận.'));
    }

    final rawData = body['data'];
    String rawText = '';
    if (rawData is String) {
      rawText = rawData.trim();
    } else if (rawData is Map) {
      final map = NativePhase3Parsers.asMap(rawData);
      rawText = NativePhase3Parsers.str(
        map['file_pdf'] ??
            map['FileBase64'] ??
            map['noi_dung'] ??
            map['data'] ??
            map['url'],
      );
    }

    if (rawText.isEmpty) {
      throw Exception('Cổng trường chưa trả về tệp PDF cho giấy chứng nhận này.');
    }
    if (rawText.startsWith('http://') || rawText.startsWith('https://')) {
      return (bytes: null, url: rawText);
    }

    final cleaned = rawText.contains(',')
        ? rawText.substring(rawText.indexOf(',') + 1).replaceAll(RegExp(r'\s+'), '')
        : rawText.replaceAll(RegExp(r'\s+'), '');
    return (bytes: base64Decode(cleaned), url: null);
  }

  // -------------------------------------------------------------------------
  // KÝ TÚC XÁ (mds/w-*)
  // -------------------------------------------------------------------------

  String _pickDormDate(
    List<dynamic> sources,
    List<String> keys,
  ) {
    for (final raw in sources) {
      final map = NativePhase3Parsers.asMap(raw);
      for (final k in keys) {
        final v = NativePhase3Parsers.str(map[k]);
        if (v.isNotEmpty) return v;
      }
      for (final entry in map.entries) {
        if (entry.value is Map) {
          final sub = NativePhase3Parsers.asMap(entry.value);
          for (final k in keys) {
            final v = NativePhase3Parsers.str(sub[k]);
            if (v.isNotEmpty) return v;
          }
        }
      }
    }
    return '';
  }


  Future<DormBundle> fetchDormBundle(
    UniversityProfile school, {
    required String studentId,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return DormBundle(
        studentId: studentId.isNotEmpty ? studentId : 'K215480106001',
        isFixedDateRange: true,
        fixedStartDate: '01/09/2026',
        fixedEndDate: '30/06/2027',
        pricingMode: 2,
        statusNotice: '',
        orders: const [
          DormOrderItem(
            id: 'demo_ktx_1',
            orderCode: '00001053',
            buildingName: 'Tòa K3',
            roomName: 'Phòng 404',
            fromDate: '01/09/2026',
            toDate: '30/06/2027',
            registeredAt: '25/08/2026',
            statusText: 'Chờ duyệt',
            price: 250000,
            canDelete: true,
          ),
        ],
        residentTypes: const [
          DormLookupOption(id: '1', name: 'Sinh viên chính quy', rawId: 1),
        ],
        priorityTypes: const [
          DormLookupOption(id: '0', name: 'Không thuộc diện ưu tiên', rawId: 0),
          DormLookupOption(id: '1', name: 'Hộ nghèo / Cận nghèo', rawId: 1),
        ],
        roomQualities: const [
          DormLookupOption(id: '1', name: 'Phòng tiêu chuẩn (8 người)', rawId: 1),
          DormLookupOption(id: '2', name: 'Phòng dịch vụ (4 người)', rawId: 2),
        ],
      );
    }

    final maSv = Uri.encodeQueryComponent(studentId);
    final checkFut = studentId.isEmpty
        ? Future<Response<dynamic>?>.value(null)
        : _postRaw('${school.fullApiUrl(ktxCheckStatusPath)}?MaSV=$maSv', data: '')
            .then<Response<dynamic>?>((v) => v)
            .catchError((_) => null);

    final ordersFut = studentId.isEmpty
        ? Future<Response<dynamic>?>.value(null)
        : _postRaw('${school.fullApiUrl(ktxOrdersPath)}?MaDTKTX=$maSv', data: '')
            .then<Response<dynamic>?>((v) => v)
            .catchError((_) => null);

    final lookupFut = _postRaw(school.fullApiUrl(ktxLookupPath), data: '')
        .then<Response<dynamic>?>((v) => v)
        .catchError((_) => null);

    final checkRes = await checkFut;
    final ordersRes = await ordersFut;
    final lookupRes = await lookupFut;

    final checkRoot =
        checkRes == null ? const <String, dynamic>{} : _toMap(checkRes.data);
    final checkData = NativePhase3Parsers.asMap(checkRoot['data']);

    final ordersRoot =
        ordersRes == null ? const <String, dynamic>{} : _toMap(ordersRes.data);
    final rawOrdersContainer = ordersRoot['data'];
    final ordersData = NativePhase3Parsers.asMap(rawOrdersContainer);

    List<dynamic> rawOrders = rawOrdersContainer is List
        ? rawOrdersContainer
        : NativePhase3Parsers.asList(
            ordersData['ds_don_dang_ky'] ??
                ordersData['ds_don_ktx'] ??
                ordersData['ds_don_phong_dang_ky'] ??
                ordersData['ds_phong_dang_ky'] ??
                ordersData['ds_don_luu_tru'] ??
                ordersData['ds_dang_ky_ktx'],
          );
    if (rawOrders.isEmpty) {
      for (final entry in ordersData.entries) {
        if (entry.value is List && (entry.value as List).isNotEmpty) {
          final first = (entry.value as List).first;
          if (first is Map &&
              (first.containsKey('id_don_ktx') ||
                  first.containsKey('ma_phong_ktx') ||
                  first.containsKey('ten_phong_ktx') ||
                  first.containsKey('so_don'))) {
            rawOrders = entry.value as List;
            break;
          }
        }
      }
    }

    final orders = rawOrders
        .map((e) => DormOrderItem.fromJson(NativePhase3Parsers.asMap(e)))
        .toList();

    DormExtensionInfo? extInfo;
    final rawExt = NativePhase3Parsers.asMap(ordersData['thong_tin_gia_han']);
    if (rawExt.isNotEmpty) {
      extInfo = DormExtensionInfo.fromJson(
        rawExt,
        notice: NativePhase3Parsers.str(ordersData['thong_bao_gia_han_ktx']),
      );
    }

    final lookupRoot =
        lookupRes == null ? const <String, dynamic>{} : _toMap(lookupRes.data);
    final lookupData = NativePhase3Parsers.asMap(lookupRoot['data']);

    List<DormLookupOption> parseLookup(dynamic raw) {
      return NativePhase3Parsers.asList(raw)
          .map((e) => DormLookupOption.fromJson(NativePhase3Parsers.asMap(e)))
          .where((o) => o.id.isNotEmpty && o.name.isNotEmpty)
          .toList();
    }

    final dateSources = [checkData, checkRoot, lookupData];
    final startDateRaw = _pickDormDate(dateSources, const [
      'tu_ngay_dk',
      'tu_ngay_lt',
      'tu_ngay',
      'ngay_bat_dau_dk',
      'ngay_bat_dau',
      'ngay_bd',
      'tu_ngay_hd',
      'tu_ngay_hop_dong',
    ]);
    final endDateRaw = _pickDormDate(dateSources, const [
      'den_ngay_dk',
      'den_ngay_lt',
      'den_ngay',
      'ngay_ket_thuc_dk',
      'ngay_ket_thuc',
      'ngay_kt',
      'den_ngay_hd',
      'den_ngay_hop_dong',
    ]);

    final isFixedDateRange = NativePhase3Parsers.toBool(
      checkData['is_gan_thoi_gian_dk'],
    );
    final rawPricingMode = checkData['hinh_thuc_tinh_don_gia_hd'];
    final pricingMode = rawPricingMode != null
        ? NativePhase3Parsers.toInt(rawPricingMode)
        : (isFixedDateRange ? 2 : null);

    if (kDebugMode) {
      debugPrint(
        '[KTX checkData] keys=${checkData.keys.toList()} | '
        'isFixed=$isFixedDateRange | start=$startDateRaw | end=$endDateRaw | '
        'orders=${orders.length}',
      );
      if (rawOrders.isNotEmpty && rawOrders.first is Map) {
        debugPrint(
          '[KTX order0] keys=${(rawOrders.first as Map).keys.toList()}',
        );
      }
    }

    return DormBundle(
      studentId: studentId,
      isCurrentlyStaying: NativePhase3Parsers.toBool(
        checkData['is_dang_luu_tru_ktx'],
      ),
      isWholeRoomMode: NativePhase3Parsers.toBool(
        checkData['is_dang_ky_nguyen_phong'],
      ),
      isOpenWithoutDate: NativePhase3Parsers.toBool(
        checkData['is_mo_dang_ky_khong_theo_ngay'],
      ),
      isFixedDateRange: isFixedDateRange,
      fixedStartDate: formatDormDateLabel(startDateRaw),
      fixedEndDate: formatDormDateLabel(endDateRaw),
      pricingMode: pricingMode,
      statusNotice: NativePhase3Parsers.stripHtml(
        checkData['mesError'],
      ),
      orders: orders,
      extensionInfo: extInfo,
      residentTypes: parseLookup(lookupData['ds_doi_tuong_luu_tru']),
      priorityTypes: parseLookup(lookupData['ds_dien_uu_tien']),
      roomQualities: parseLookup(lookupData['ds_chat_luong_phong']),
    );
  }

  Future<List<DormRoomOption>> searchDormRooms(
    UniversityProfile school, {
    required String fromDateDmy,
    required String toDateDmy,
    dynamic roomQualityId,
    bool isWholeRoom = false,
    int? pricingMode,
    dynamic priorityId,
    String priorityReason = '',
    dynamic residentTypeId,
    dynamic genderValue,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return const [
        DormRoomOption(
          roomId: 'demo_r1',
          buildingCode: 'K3',
          buildingName: 'Tòa K3',
          roomCode: '404',
          roomName: 'Phòng 404',
          floor: 4,
          capacity: 8,
          availableSlots: 2,
          price: 250000,
          qualityName: 'Phòng tiêu chuẩn',
          genderText: 'Nam',
          raw: {'id_phong_ktx': 'demo_r1', 'ma_phong_ktx': '404'},
        ),
        DormRoomOption(
          roomId: 'demo_r2',
          buildingCode: 'K3',
          buildingName: 'Tòa K3',
          roomCode: '407',
          roomName: 'Phòng 407',
          floor: 4,
          capacity: 8,
          availableSlots: 4,
          price: 250000,
          qualityName: 'Phòng tiêu chuẩn',
          genderText: 'Nam',
          raw: {'id_phong_ktx': 'demo_r2', 'ma_phong_ktx': '407'},
        ),
      ];
    }

    final payload = <String, dynamic>{
      'tu_ngay': fromDateDmy,
      'den_ngay': toDateDmy,
      'id_chat_luong_phong': roomQualityId,
      'is_nguyen_phong': isWholeRoom,
      'hinh_thuc_tinh_don_gia_hd': pricingMode,
      'id_dien_uu_tien': priorityId,
      'ly_do_uu_tien': priorityReason.trim().isEmpty ? null : priorityReason.trim(),
      'id_doi_tuong_luu_tru': residentTypeId,
      'phai': genderValue,
    };

    final res = await _postRaw(
      school.fullApiUrl(ktxSearchRoomsPath),
      data: payload,
    );
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Không tìm thấy phòng ký túc xá phù hợp.'));
    }

    final data = NativePhase3Parsers.asMap(body['data']);
    final isDhhn = NativePhase3Parsers.toBool(data['is_DHHN']);
    final rawList = isDhhn
        ? NativePhase3Parsers.asList(data['ds_day_phong_ktx_DHHN'])
        : NativePhase3Parsers.asList(data['ds_phong_ktx']);

    final rooms = rawList
        .map((e) => DormRoomOption.fromJson(NativePhase3Parsers.asMap(e)))
        .toList();

    rooms.sort((a, b) {
      final byBld = a.buildingCode.compareTo(b.buildingCode);
      if (byBld != 0) return byBld;
      final byFloor = a.floor.compareTo(b.floor);
      if (byFloor != 0) return byFloor;
      return a.roomCode.compareTo(b.roomCode);
    });
    return rooms;
  }

  Future<String> submitDormRegistration(
    UniversityProfile school, {
    required String studentId,
    required String idCard,
    required String fullName,
    required dynamic genderValue,
    required String dateOfBirth,
    required String phone,
    required String email,
    required String placeOfBirth,
    required String address,
    required dynamic residentTypeId,
    dynamic priorityId,
    String priorityReason = '',
    required String fromDateDmy,
    required String toDateDmy,
    required bool isOpenWithoutDate,
    bool isWholeRoom = false,
    DormRoomOption? selectedRoom,
    bool isDemo = false,
  }) async {
    if (isDemo) {
      return 'Đã gửi đơn đăng ký Ký túc xá thành công (Demo).';
    }

    final payload = <String, dynamic>{
      'so_cmnd_dt': idCard.trim(),
      'ho_ten_dt': fullName.trim(),
      'phai_dt': genderValue,
      'ngay_sinh_dt': dateOfBirth.trim(),
      'dien_thoai': phone.trim(),
      'email': email.trim(),
      'noi_sinh_dt': placeOfBirth.trim(),
      'dc_dchk_dt': address.trim(),
      'id_doi_tuong_luu_tru': residentTypeId,
      'id_uu_tien_ktx': priorityId,
      'ly_do_uu_tien': priorityReason.trim(),
      'ma_sv': studentId.trim(),
      'tu_ngay_lt': fromDateDmy,
      'den_ngay_lt': toDateDmy,
    };

    if (!isOpenWithoutDate && selectedRoom != null) {
      final roomEntry = Map<String, dynamic>.from(selectedRoom.raw);
      roomEntry['is_nguyen_phong'] = isWholeRoom;
      payload['ds_don_dang_ky'] = [roomEntry];
    }

    final res = await _postRaw(
      school.fullApiUrl(ktxSubmitPath),
      data: payload,
    );
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Đăng ký ký túc xá không thành công.'));
    }
    return _messageOf(body, 'Đăng ký ký túc xá thành công.');
  }

  Future<String> deleteDormOrder(
    UniversityProfile school, {
    required String orderId,
    bool isDemo = false,
  }) async {
    if (isDemo) return 'Đã rút đơn đăng ký KTX (Demo).';
    final url =
        '${school.fullApiUrl(ktxDeleteOrderPath)}?IDDonKTX=${Uri.encodeQueryComponent(orderId)}';
    final res = await _postRaw(url, data: '');
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Không rút được đơn đăng ký KTX.'));
    }
    return _messageOf(body, 'Đã rút đơn đăng ký KTX thành công.');
  }

  Future<String> submitDormExtension(
    UniversityProfile school, {
    required DormExtensionInfo extensionInfo,
    required int statusCode,
    bool isDemo = false,
  }) async {
    if (isDemo) return 'Đã cập nhật đăng ký gia hạn KTX (Demo).';
    final payload = Map<String, dynamic>.from(extensionInfo.raw);
    payload['trang_thai_gia_han'] = statusCode;
    final res = await _postRaw(
      school.fullApiUrl(ktxExtendPath),
      data: payload,
    );
    final body = _toMap(res.data);
    if (_statusCodeOf(body) != 200) {
      throw Exception(_messageOf(body, 'Không lưu được trạng thái gia hạn KTX.'));
    }
    return _messageOf(body, 'Đã lưu đăng ký gia hạn KTX thành công.');
  }
}
