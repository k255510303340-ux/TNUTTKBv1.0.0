class TnutConfig {
  TnutConfig._();

  static const String portalName = 'Cổng Sinh Viên TNUT';
  static const String baseUrl = 'https://portal.tnut.edu.vn';

  /// Đã xác nhận từ Network (F12) trên portal.tnut.edu.vn.
  static const String apiPrefix = '/api';

  /// Endpoint đăng nhập theo chuẩn AQTech/Edusoft.
  static const String loginPath = '/auth/login';
  static const bool useFormUrlEncodedLogin = true;

  /// Endpoint lõi + Phiếu báo & Nộp học phí (EduBill) + Hóa đơn điện tử.
  static const String semestersPath = '/sch/w-locdshockytkbuser';
  static const String schedulesPath = '/sch/w-locdstkbtuanusertheohocky';
  static const String examsPath = '/epm/w-locdslichthisvtheohocky';
  static const String tuitionsPath = '/rms/w-locdstonghophocphisv';
  static const String gradesPath = '/srm/w-locdsdiemsinhvien';
  static const String receiptsPath = '/merchant/w-locdsphieubaohocphisinhvien';
  static const String electronicInvoiceListPath = '/rms/w-locdshoadondientu';
  static const String electronicInvoiceDownloadVnptPath =
      '/rms/w-taihoadondientuvnpt';

  /// Các endpoint mở rộng trên portal.tnut.edu.vn (1 mục = 1 API).
  static const String newsPath = '/web/w-locdsthongbao';
  static const String publicNewsPath = '/web/w-locdsbaiviet';
  static const String profilePath = '/dkmh/w-locsinhvieninfo';
  static const String academicSummaryPath = '/dkmh/w-inketquahoctap';
  static const String curriculumPath = '/sch/w-locdsctdtsinhvien';
  static const String registrationPath = '/dkmh/w-locdskqdkmhsinhvien';
  static const String registrationOpenCoursesPath = '/dkmh/w-locdsnhomto';
  static const String surveySemestersPath = '/zms/w-locdshockydanhgia';
  static const String surveyPath = '/zms/w-locdsformdanhgia';
  static const String attendancePath = '/schPlus/w-LocDuLieuSinhVienDiemDanh';

  /// Đợt Native 1: TKB học kỳ, Môn tiên quyết, Kết quả xét tốt nghiệp.
  static const String semesterSchedulePath = '/sch/w-locdstkbhockytheodoituong';
  static const String prerequisiteTypesPath = '/rms/w-locdsloaitienquyet';
  static const String prerequisitesPath = '/rms/w-locdsmontienquyet';
  static const String graduationReviewPath = '/srm/w-xemkqtotnghiepsinhvien';

  static const String oneStopPath = '';

  /// Đổi thành 0 nếu trên web trường trạng thái 0 mới là Có mặt.
  static const int attendancePresentStatusCode = 0;

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 20);

  static bool isExternalUrl(String path) {
    final trimmed = path.trim().toLowerCase();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  static String fullPath(String path) {
    final trimmed = path.trim();
    if (isExternalUrl(trimmed)) {
      return trimmed;
    }
    final clean = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$apiPrefix$clean';
  }
}
