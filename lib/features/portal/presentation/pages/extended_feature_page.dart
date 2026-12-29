// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/features/portal/electronic_invoice_file_helper.dart';
import 'package:tnut_student_app/features/portal/electronic_invoice_section.dart';
import 'package:tnut_student_app/features/portal/data/extended_portal_repository.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/presentation/widgets/course_action_button.dart';

enum _ExtendedModuleKind {
  news('news', 'Thông báo & Tin tức'),
  profile('profile', 'Hồ sơ sinh viên'),
  academicSummary('academic_summary', 'Thống kê học tập'),
  curriculum('curriculum', 'Chương trình đào tạo'),
  registration('registration', 'Đăng ký học phần'),
  survey('survey', 'Khảo sát đánh giá'),
  receipts('receipts', 'Phiếu báo & Nộp học phí'),
  attendance('attendance', 'Kết quả điểm danh'),
  oneStop('one_stop', 'Một cửa hành chính');

  final String id;
  final String title;

  const _ExtendedModuleKind(this.id, this.title);

  static _ExtendedModuleKind fromId(String id) {
    return switch (id.trim()) {
      'news' => _ExtendedModuleKind.news,
      'profile' => _ExtendedModuleKind.profile,
      'academic_summary' => _ExtendedModuleKind.academicSummary,
      'curriculum' => _ExtendedModuleKind.curriculum,
      'registration' => _ExtendedModuleKind.registration,
      'survey' => _ExtendedModuleKind.survey,
      'receipts' => _ExtendedModuleKind.receipts,
      'attendance' => _ExtendedModuleKind.attendance,
      'one_stop' => _ExtendedModuleKind.oneStop,
      _ => _ExtendedModuleKind.news,
    };
  }
}

enum _NoticeFilter { all, mustRead, unread }

enum _CurriculumFilter { all, mandatory, elective, passed, notPassed }

enum _RegistrationCourseFilter { all, retake, curriculum }

class _SurveyPayload {
  final List<SurveySemesterItem> semesters;
  final int selectedSemester;
  final SurveyFormResponse forms;

  const _SurveyPayload({
    required this.semesters,
    required this.selectedSemester,
    required this.forms,
  });
}

class _RegistrationPayload {
  final RegistrationResultResponse registered;
  final OpenCoursesResponse openCourses;
  final String openCoursesError;

  const _RegistrationPayload({
    required this.registered,
    required this.openCourses,
    this.openCoursesError = '',
  });
}

class ExtendedFeaturePage extends ConsumerStatefulWidget {
  final UniversityProfile school;
  final String featureId;
  final ExtendedPortalRepository? repository;
  final bool initialRetakeOnly;
  final String? customTitle;

  const ExtendedFeaturePage({
    super.key,
    required this.school,
    required this.featureId,
    this.repository,
    this.initialRetakeOnly = false,
    this.customTitle,
  });

  @override
  ConsumerState<ExtendedFeaturePage> createState() =>
      _ExtendedFeaturePageState();
}

class _ExtendedFeaturePageState extends ConsumerState<ExtendedFeaturePage> {
  static const List<int> _defaultSemesters = [
    20262,
    20261,
    20253,
    20252,
    20251,
  ];

  late _ExtendedModuleKind _module;
  Future<dynamic>? _future;

  _NoticeFilter _noticeFilter = _NoticeFilter.all;
  int _curriculumPlanType = 1; // 1 = Kế hoạch, 2 = Thực hiện
  _CurriculumFilter _curriculumFilter = _CurriculumFilter.all;
  final Set<String> _expandedCurriculumSemesters = {};
  bool _initializedCurriculumExpand = false;

  final Set<String> _expandedRegistrationIds = {};
  int _registrationTab = 0; // 0 = Môn mở đăng ký, 1 = Đã đăng ký
  String _registrationQuery = '';
  bool _onlyAvailableCourses = false;
  late _RegistrationCourseFilter _registrationFilter;

  int _selectedAcademicSemester = 20261;
  int _selectedAttendanceSemester = 20262;
  final Set<String> _expandedAttendanceCodes = {};

  List<SurveySemesterItem> _cachedSurveySemesters = const [];
  int? _selectedSurveySemester;
  int _invoiceRefreshTick = 0;

  @override
  void initState() {
    super.initState();
    _module = _ExtendedModuleKind.fromId(widget.featureId);
    _registrationFilter = widget.initialRetakeOnly
        ? _RegistrationCourseFilter.retake
        : _RegistrationCourseFilter.all;
    _future = _createFuture(widget.school);
  }

  @override
  void didUpdateWidget(covariant ExtendedFeaturePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.featureId != widget.featureId ||
        oldWidget.school.id != widget.school.id ||
        oldWidget.repository != widget.repository) {
      _module = _ExtendedModuleKind.fromId(widget.featureId);
      _initializedCurriculumExpand = false;
      _expandedCurriculumSemesters.clear();
      _cachedSurveySemesters = const [];
      _selectedSurveySemester = null;
      _future = _createFuture(widget.school);
    }
    if (oldWidget.initialRetakeOnly != widget.initialRetakeOnly) {
      _registrationFilter = widget.initialRetakeOnly
          ? _RegistrationCourseFilter.retake
          : _RegistrationCourseFilter.all;
    }
  }

  Future<dynamic>? _createFuture(
    UniversityProfile school, {
    bool forceRefreshSemesters = false,
  }) {
    final path = school.endpoints.pathForModule(_module.id).trim();
    if (path.isEmpty) {
      return null;
    }

    final ExtendedPortalRepository repo =
        widget.repository ?? ref.read(extendedPortalRepositoryProvider);
    return switch (_module) {
      _ExtendedModuleKind.news => repo.fetchNotices(school),
      _ExtendedModuleKind.profile => repo.fetchStudentProfile(school),
      _ExtendedModuleKind.academicSummary =>
        repo.fetchAcademicSummary(school, hocKy: _selectedAcademicSemester),
      _ExtendedModuleKind.curriculum =>
        repo.fetchCurriculum(school, loaiChuongTrinh: _curriculumPlanType),
      // Trong switch (_module):
      _ExtendedModuleKind.registration =>
        _loadRegistrationPayload(repo, school),
      _ExtendedModuleKind.survey => _loadSurveyPayload(
          repo,
          school,
          forceRefreshSemesters: forceRefreshSemesters,
        ),
      _ExtendedModuleKind.receipts => repo.fetchEduBill(school),
      _ExtendedModuleKind.attendance =>
        repo.fetchAttendance(school, nhhk: _selectedAttendanceSemester),
      _ExtendedModuleKind.oneStop => null,
    };
  }

  Future<_RegistrationPayload> _loadRegistrationPayload(
    ExtendedPortalRepository repo,
    UniversityProfile school,
  ) async {
    final registeredFuture = repo.fetchRegistrationResults(school);
    var openCourses = const OpenCoursesResponse(items: []);
    var openError = '';

    final openFuture = repo.fetchOpenCourses(school).then((value) {
      openCourses = value;
    }).catchError((Object e) {
      openError = '$e';
    });

    final registered = await registeredFuture;
    await openFuture;

    return _RegistrationPayload(
      registered: registered,
      openCourses: openCourses,
      openCoursesError: openError,
    );
  }

  Future<_SurveyPayload> _loadSurveyPayload(
    ExtendedPortalRepository repo,
    UniversityProfile school, {
    bool forceRefreshSemesters = false,
  }) async {
    var semesters = _cachedSurveySemesters;
    if (semesters.isEmpty || forceRefreshSemesters) {
      final hasSemPath =
          school.endpoints.pathForModule('survey_semesters').trim().isNotEmpty;
      if (hasSemPath) {
        try {
          semesters = await repo.fetchSurveySemesters(school);
        } catch (_) {
          semesters = const [];
        }
      }
      _cachedSurveySemesters = semesters;
    }

    var selected = _selectedSurveySemester;
    if (selected == null) {
      if (semesters.isNotEmpty && semesters.first.semesterCode > 0) {
        selected = semesters.first.semesterCode;
      } else {
        selected = 20261;
      }
      _selectedSurveySemester = selected;
    }

    final forms = await repo.fetchSurveyForms(school, hocKy: selected);
    return _SurveyPayload(
      semesters: semesters,
      selectedSemester: selected,
      forms: forms,
    );
  }

  void _reload(UniversityProfile school, {bool forceRefreshSemesters = false}) {
    setState(() {
      _future = _createFuture(
        school,
        forceRefreshSemesters: forceRefreshSemesters,
      );
    });
  }

  void _openWebPortal(
    UniversityProfile school, {
    String? customUrl,
    String? title,
  }) {
    final custom = customUrl?.trim() ?? '';
    final route = custom.isNotEmpty
        ? null
        : switch (_module) {
            _ExtendedModuleKind.news => '/#/xemthongbao',
            _ExtendedModuleKind.profile => '/#/capnhatlylich',
            _ExtendedModuleKind.academicSummary => '/#/diem',
            _ExtendedModuleKind.curriculum => '/#/ctdt',
            _ExtendedModuleKind.registration => '/#/dangkymonhoc',
            _ExtendedModuleKind.survey => '/#/home/danhgia',
            _ExtendedModuleKind.receipts => '/#/thanhtoanonline',
            _ExtendedModuleKind.attendance => '/#/dsdiemdanhcuasinhvien',
            _ExtendedModuleKind.oneStop => '/#/dkgiaychungnhan',
          };
    PortalQuickLauncher.openPortalRoute(
      context: context,
      ref: ref,
      school: school,
      title: title ?? '${_module.title} • ${school.shortName}',
      initialUrl: custom.isNotEmpty ? custom : school.normalizedBaseUrl,
      targetRoute: route,
      accentColor: school.accentColor,
    );
  }

  Future<void> _copyText(
    BuildContext context,
    String text,
    String label,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã sao chép $label.')),
    );
  }

  String _formatVnd(double amount) {
    final negative = amount < 0;
    final digits = amount.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      buf.write(digits[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buf.write('.');
      }
    }
    return '${negative ? '-' : ''}${buf.toString()} đ';
  }

  String _formatCredits(double value) {
    return value.truncateToDouble() == value
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  String _formatDateTime(DateTime? dt, {bool withTime = true}) {
    if (dt == null) {
      return '';
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${two(dt.day)}/${two(dt.month)}/${dt.year}';
    if (!withTime) {
      return date;
    }
    return '$date ${two(dt.hour)}:${two(dt.minute)}';
  }

  String _formatSemesterLabel(int code) {
    final raw = code.toString();
    if (raw.length == 5) {
      final year = raw.substring(0, 4);
      final term = raw.substring(4);
      return 'HK$term ($year)';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final allSchools = ref.watch(multiSchoolProvider).schools;
    var school = widget.school;
    for (final s in allSchools) {
      if (s.id == widget.school.id) {
        school = s;
        break;
      }
    }
    final configuredPath = school.endpoints.pathForModule(_module.id).trim();

    return Scaffold(
      body: LiquidGlassBackground(
        accentColor: school.accentColor,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: LiquidGlassCard(
                  borderRadius: 999,
                  blur: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Quay lại',
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          (widget.customTitle?.trim().isNotEmpty ?? false)
                              ? widget.customTitle!.trim()
                              : _module.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Mở trên Web',
                        icon: const Icon(Icons.open_in_new_rounded),
                        onPressed: () => _openWebPortal(school),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: configuredPath.isEmpty ||
                        _module == _ExtendedModuleKind.oneStop
                    ? _buildWebOnlyView(context, school)
                    : RefreshIndicator(
                        onRefresh: () async {
                          final next = _createFuture(
                            school,
                            forceRefreshSemesters: true,
                          );
                          setState(() {
                            _future = next;
                            _invoiceRefreshTick++;
                          });
                          if (next != null) {
                            await next.catchError((_) => null);
                          }
                        },
                        child: FutureBuilder<dynamic>(
                          future: _future,
                          builder: (ctx, snap) {
                            if (snap.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            if (snap.hasError) {
                              return _buildErrorView(
                                ctx,
                                school,
                                snap.error,
                              );
                            }
                            return _buildNativeContent(
                              ctx,
                              school,
                              snap.data,
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWebOnlyView(BuildContext context, UniversityProfile school) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 24),
        LiquidGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.public_rounded,
                size: 46,
                color: school.accentColor,
              ),
              const SizedBox(height: 12),
              Text(
                '${_module.title} hiện mở qua cổng Web',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Bạn có thể truy cập trực tiếp mục này trên ${school.shortName} ngay trong ứng dụng.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              LiquidGlassButton(
                label: 'Mở ${school.shortName} Web',
                icon: Icons.open_in_new_rounded,
                color: school.accentColor,
                onPressed: () => _openWebPortal(school),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(
    BuildContext context,
    UniversityProfile school,
    Object? error,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 40),
        LiquidGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: scheme.error,
              ),
              const SizedBox(height: 10),
              Text(
                'Không tải được dữ liệu',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openWebPortal(school),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Mở Web'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassButton(
                      label: 'Thử lại',
                      icon: Icons.refresh_rounded,
                      color: school.accentColor,
                      onPressed: () => _reload(school),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStudentProfileView(
    BuildContext context,
    UniversityProfile school,
    StudentProfileInfo profile,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (profile.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          LiquidGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.badge_outlined,
                  size: 44,
                  color: school.accentColor,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Chưa lấy được thông tin hồ sơ từ API',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Bạn có thể mở trực tiếp trang thông tin sinh viên trên cổng Web của ${school.shortName}.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                LiquidGlassButton(
                  label: 'Mở trên Web',
                  icon: Icons.open_in_new_rounded,
                  color: school.accentColor,
                  onPressed: () => _openWebPortal(school),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget buildSection(
      String title,
      IconData icon,
      List<(String, String, bool)> rows,
    ) {
      final visible = rows.where((r) => r.$2.isNotEmpty).toList();
      if (visible.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 19, color: school.accentColor),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              for (var i = 0; i < visible.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 118,
                      child: Text(
                        visible[i].$1,
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        visible[i].$2,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (visible[i].$3)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _copyText(
                            context,
                            visible[i].$2,
                            visible[i].$1.toLowerCase(),
                          ),
                          child: Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: school.accentColor,
                          ),
                        ),
                      ),
                  ],
                ),
                if (i < visible.length - 1) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        LiquidGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: school.accentColor.withValues(alpha: 0.16),
                child: Icon(
                  Icons.person_rounded,
                  size: 30,
                  color: school.accentColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.fullName.isEmpty
                          ? 'Sinh viên ${school.shortName}'
                          : profile.fullName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (profile.studentId.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'MSSV: ${profile.studentId}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: school.accentColor,
                        ),
                      ),
                    ],
                    if (profile.status.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _buildStatusBadge(
                        profile.status,
                        const Color(0xFF16A34A),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        buildSection('Thông tin đào tạo', Icons.school_outlined, [
          ('Lớp', profile.className, true),
          ('Ngành', profile.major, false),
          ('Chuyên ngành', profile.specialization, false),
          ('Khoa', profile.faculty, false),
          ('Hệ đào tạo', profile.educationSystem, false),
          ('Niên khóa', profile.academicYear, false),
          ('Cố vấn HT', profile.advisor, false),
        ]),
        buildSection('Thông tin cá nhân', Icons.badge_outlined, [
          ('Ngày sinh', profile.dateOfBirth, false),
          ('Giới tính', profile.gender, false),
          ('Nơi sinh', profile.placeOfBirth, false),
          ('CCCD / CMND', profile.idCard, true),
          ('Dân tộc', profile.ethnicity, false),
          ('Tôn giáo', profile.religion, false),
        ]),
        buildSection('Liên hệ', Icons.contact_phone_outlined, [
          ('Điện thoại', profile.phone, true),
          ('Email trường', profile.email, true),
          ('Email cá nhân', profile.personalEmail, true),
          ('Địa chỉ', profile.address, false),
        ]),
      ],
    );
  }

  Widget _buildRegistrationHubView(
    BuildContext context,
    UniversityProfile school,
    _RegistrationPayload payload,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final openList = payload.openCourses.items;
    final registeredMap = <String, RegisteredCourseItem>{
      for (final r in payload.registered.realCourses)
        if (r.classGroupId.isNotEmpty) r.classGroupId: r,
    };

    final retakeCount = openList.where((c) => c.isFailed).length;
    final curriculumCount = openList.where((c) => c.isInCurriculum).length;

    final filtered = openList.where((c) {
      final matchScope = switch (_registrationFilter) {
        _RegistrationCourseFilter.all => true,
        _RegistrationCourseFilter.retake => c.isFailed,
        _RegistrationCourseFilter.curriculum => c.isInCurriculum,
      };
      if (!matchScope) return false;
      if (_onlyAvailableCourses && !c.hasSlots) return false;
      if (_registrationQuery.isEmpty) return true;
      final q = _registrationQuery;
      return c.subjectCode.toLowerCase().contains(q) ||
          c.subjectName.toLowerCase().contains(q) ||
          c.groupCode.toLowerCase().contains(q) ||
          c.className.toLowerCase().contains(q) ||
          c.scheduleText.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildPillChip(
                        label: 'Môn mở ĐK (${openList.length})',
                        selected: _registrationTab == 0,
                        accentColor: school.accentColor,
                        onTap: () => setState(() => _registrationTab = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildPillChip(
                        label:
                            'Đã đăng ký (${payload.registered.realCourses.length})',
                        selected: _registrationTab == 1,
                        accentColor: school.accentColor,
                        onTap: () => setState(() => _registrationTab = 1),
                      ),
                    ),
                  ],
                ),
                if (_registrationTab == 0) ...[
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setState(
                      () => _registrationQuery = v.trim().toLowerCase(),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Tìm mã môn, tên môn, nhóm, lớp...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildPillChip(
                          label: 'Tất cả (${openList.length})',
                          selected: _registrationFilter ==
                              _RegistrationCourseFilter.all,
                          accentColor: school.accentColor,
                          onTap: () => setState(
                            () => _registrationFilter =
                                _RegistrationCourseFilter.all,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildPillChip(
                          label: 'Học lại / Thi lại ($retakeCount)',
                          selected: _registrationFilter ==
                              _RegistrationCourseFilter.retake,
                          accentColor: const Color(0xFF9333EA),
                          onTap: () => setState(
                            () => _registrationFilter =
                                _RegistrationCourseFilter.retake,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildPillChip(
                          label: 'Trong CTĐT ($curriculumCount)',
                          selected: _registrationFilter ==
                              _RegistrationCourseFilter.curriculum,
                          accentColor: school.accentColor,
                          onTap: () => setState(
                            () => _registrationFilter =
                                _RegistrationCourseFilter.curriculum,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _buildPillChip(
                        label: 'Chỉ môn còn chỗ',
                        selected: _onlyAvailableCourses,
                        accentColor: school.accentColor,
                        onTap: () => setState(
                          () => _onlyAvailableCourses = !_onlyAvailableCourses,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _openWebPortal(
                          school,
                          customUrl:
                              '${school.normalizedBaseUrl}/#/dangkymonhoc',
                          title: 'Đăng ký môn học',
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Mở Web'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: _registrationTab == 1
              ? _buildRegistrationView(context, school, payload.registered)
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    if (payload.openCoursesError.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildEmptyCard(
                          context,
                          'Không tải được danh sách môn mở: ${payload.openCoursesError}',
                        ),
                      )
                    else if (filtered.isEmpty)
                      _buildEmptyCard(
                        context,
                        _registrationFilter ==
                                    _RegistrationCourseFilter.retake &&
                                openList.isNotEmpty
                            ? 'Không có môn học lại / thi lại nào phù hợp bộ lọc.'
                            : (payload.openCourses.message.isNotEmpty
                                ? payload.openCourses.message
                                : 'Chưa có môn học mở cho đăng ký (hoặc đang ngoài đợt ĐK).'),
                      )
                    else
                      for (final c in filtered)
                        _buildOpenCourseCard(
                          context,
                          school,
                          c,
                          registeredMap[c.idToHoc],
                          scheme,
                        ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildOpenCourseCard(
    BuildContext context,
    UniversityProfile school,
    OpenCourseGroup c,
    RegisteredCourseItem? regItem,
    ColorScheme scheme,
  ) {
    final isReg = c.isRegistered || regItem != null;
    final canAct = c.idToHoc.isNotEmpty &&
        (isReg
            ? (regItem?.canDelete ?? c.isEnabled)
            : (c.isEnabled && c.hasSlots));
    final lockReason = isReg
        ? ((regItem != null &&
                !regItem.canDelete &&
                regItem.deleteReason.isNotEmpty)
            ? regItem.deleteReason
            : (!c.isEnabled ? c.disabledReason : ''))
        : (!c.isEnabled ? c.disabledReason : '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LiquidGlassCard(
        borderRadius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    c.subjectName,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(
                  isReg
                      ? 'Đã ĐK'
                      : (c.hasSlots
                          ? 'Còn ${c.remainingSlots}/${c.maxSlots}'
                          : 'Hết chỗ'),
                  isReg
                      ? const Color(0xFF16A34A)
                      : (c.hasSlots
                          ? school.accentColor
                          : const Color(0xFFDC2626)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (c.subjectCode.isNotEmpty)
                  _buildStatusBadge(c.subjectCode, school.accentColor),
                if (c.groupCode.isNotEmpty)
                  _buildStatusBadge(
                    'Nhóm ${c.groupCode}',
                    c.isRetakeGroup
                        ? const Color(0xFF9333EA)
                        : const Color(0xFF0284C7),
                  ),
                if (c.isFailed)
                  _buildStatusBadge('Học lại', const Color(0xFF9333EA)),
                if (c.credits > 0)
                  _buildStatusBadge(
                    '${_formatCredits(c.credits)} TC',
                    const Color(0xFF7C3AED),
                  ),
                if (c.className.isNotEmpty)
                  _buildStatusBadge(c.className, const Color(0xFFD97706)),
              ],
            ),
            if (c.scheduleText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                c.scheduleText,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (!canAct && lockReason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                lockReason,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (canAct) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: CourseActionButton(
                  school: school,
                  groupId: c.idToHoc,
                  courseCode: c.subjectCode,
                  courseName: c.subjectName,
                  groupCode: c.groupCode,
                  isRegistered: isReg,
                  onRefreshLists: () async {
                    if (!mounted) return;
                    _reload(school);
                    final f = _future;
                    if (f != null) await f;
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNativeContent(
    BuildContext context,
    UniversityProfile school,
    dynamic data,
  ) {
    if (data == null) {
      return _buildEmptyCard(context, 'Chưa có dữ liệu để hiển thị.');
    }

    return switch (_module) {
      _ExtendedModuleKind.news =>
        _buildNoticesView(context, school, data as PortalNoticeFeed),
      _ExtendedModuleKind.profile => _buildStudentProfileView(
          context,
          school,
          data as StudentProfileInfo,
        ),
      _ExtendedModuleKind.academicSummary => _buildAcademicSummaryView(
          context,
          school,
          data as AcademicSummaryResponse,
        ),
      _ExtendedModuleKind.curriculum =>
        _buildCurriculumView(context, school, data as CurriculumResponse),
      // Trong switch (_module) của _buildNativeContent:
      _ExtendedModuleKind.registration => _buildRegistrationHubView(
          context,
          school,
          data as _RegistrationPayload,
        ),
      _ExtendedModuleKind.survey =>
        _buildSurveyView(context, school, data as _SurveyPayload),
      _ExtendedModuleKind.receipts =>
        _buildEduBillView(context, school, data as EduBillSummary),
      _ExtendedModuleKind.attendance =>
        _buildAttendanceView(context, school, data as AttendanceResponse),
      _ExtendedModuleKind.oneStop => _buildWebOnlyView(context, school),
    };
  }

  // -------------------------------------------------------------------------
  // 1. THÔNG BÁO & TIN TỨC
  // -------------------------------------------------------------------------

  Widget _buildNoticesView(
    BuildContext context,
    UniversityProfile school,
    PortalNoticeFeed feed,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = feed.items.where((item) {
      return switch (_noticeFilter) {
        _NoticeFilter.all => true,
        _NoticeFilter.mustRead => item.isMustRead,
        _NoticeFilter.unread => !item.isRead,
      };
    }).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${feed.totalItems} thông báo',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  _buildStatusBadge(
                    feed.unreadCount > 0
                        ? '${feed.unreadCount} chưa đọc'
                        : 'Đã đọc hết',
                    feed.unreadCount > 0
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildPillChip(
                    label: 'Tất cả (${feed.items.length})',
                    selected: _noticeFilter == _NoticeFilter.all,
                    accentColor: school.accentColor,
                    onTap: () =>
                        setState(() => _noticeFilter = _NoticeFilter.all),
                  ),
                  _buildPillChip(
                    label: 'Bắt buộc đọc',
                    selected: _noticeFilter == _NoticeFilter.mustRead,
                    accentColor: school.accentColor,
                    onTap: () =>
                        setState(() => _noticeFilter = _NoticeFilter.mustRead),
                  ),
                  _buildPillChip(
                    label: 'Chưa đọc',
                    selected: _noticeFilter == _NoticeFilter.unread,
                    accentColor: school.accentColor,
                    onTap: () =>
                        setState(() => _noticeFilter = _NoticeFilter.unread),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _buildEmptyCard(context, 'Không có thông báo trong mục lọc này.')
        else
          for (final item in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LiquidGlassCard(
                borderRadius: 22,
                padding: const EdgeInsets.all(15),
                onTap: () => _showNoticeDetailSheet(context, school, item),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 6, right: 8),
                            decoration: const BoxDecoration(
                              color: Color(0xFFDC2626),
                              shape: BoxShape.circle,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            item.title.isEmpty ? 'Thông báo' : item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (item.isMustRead)
                          _buildStatusBadge(
                            'Bắt buộc',
                            const Color(0xFFD97706),
                          ),
                        if (item.hasEmbeddedImages)
                          _buildStatusBadge(
                            'Có hình ảnh',
                            school.accentColor,
                          ),
                        if (item.links.isNotEmpty)
                          _buildStatusBadge(
                            '${item.links.length} liên kết',
                            const Color(0xFF0284C7),
                          ),
                      ],
                    ),
                    if (item.plainText.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        item.plainText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (item.sender.isNotEmpty) item.sender,
                        if (item.sentAt != null) _formatDateTime(item.sentAt),
                      ].join(' • '),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: school.accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _showNoticeDetailSheet(
    BuildContext context,
    UniversityProfile school,
    PortalNotice notice,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: LiquidGlassCard(
                borderRadius: 28,
                blur: 24,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        controller: scrollCtrl,
                        children: [
                          Text(
                            notice.title.isEmpty ? 'Thông báo' : notice.title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            [
                              if (notice.sender.isNotEmpty) notice.sender,
                              if (notice.audience.isNotEmpty) notice.audience,
                              if (notice.sentAt != null)
                                _formatDateTime(notice.sentAt),
                            ].join(' • '),
                            style: TextStyle(
                              fontSize: 12,
                              color: school.accentColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (notice.readAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Đã xem lúc: ${_formatDateTime(notice.readAt)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (notice.plainText.isNotEmpty)
                            SelectableText(
                              notice.plainText,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                          if (notice.plainText.isEmpty &&
                              notice.embeddedImages.isEmpty &&
                              notice.links.isEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Thông báo này không có nội dung văn bản trực tiếp (có thể là file đính kèm hoặc bảng danh sách trên cổng Web).',
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  LiquidGlassButton(
                                    label: 'Mở trên cổng Web',
                                    icon: Icons.open_in_new_rounded,
                                    color: school.accentColor,
                                    onPressed: () {
                                      Navigator.of(sheetCtx).pop();
                                      _openWebPortal(
                                        school,
                                        title: notice.title,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                          for (final bytes in notice.embeddedImages) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.memory(
                                bytes,
                                width: double.infinity,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Container(
                                  padding: const EdgeInsets.all(14),
                                  color: scheme.surfaceContainerHighest,
                                  child: const Text(
                                    'Không thể hiển thị ảnh đính kèm.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          if (notice.links.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'Liên kết trong thông báo',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final url in notice.links)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: LiquidGlassCard(
                                  borderRadius: 16,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  onTap: () => _openWebPortal(
                                    school,
                                    customUrl: url,
                                    title: notice.title,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.link_rounded,
                                        size: 18,
                                        color: school.accentColor,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          url,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: school.accentColor,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Sao chép liên kết',
                                        icon: const Icon(
                                          Icons.copy_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () => _copyText(
                                          sheetCtx,
                                          url,
                                          'liên kết',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                          if (notice.feedback.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _buildInfoBanner(
                              context,
                              icon: Icons.chat_bubble_outline_rounded,
                              color: school.accentColor,
                              text: 'Phản hồi: ${notice.feedback}',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: const Text('Đóng'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // 2. THỐNG KÊ KẾT QUẢ HỌC TẬP (w-inketquahoctap)
  // -------------------------------------------------------------------------

  Widget _buildAcademicSummaryView(
    BuildContext context,
    UniversityProfile school,
    AcademicSummaryResponse summary,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final metrics = <MapEntry<String, String>>[
      MapEntry('Số lượng 1', '${summary.count1}'),
      MapEntry('Số lượng 2', '${summary.count2}'),
      MapEntry('Số lượng 3', '${summary.count3}'),
      MapEntry('Số lượng 4', '${summary.count4}'),
      MapEntry('Chỉ số TB 1', summary.avg1.toStringAsFixed(2)),
      MapEntry('Chỉ số TB 2', summary.avg2.toStringAsFixed(2)),
      MapEntry('Chỉ số TB 3', summary.avg3.toStringAsFixed(2)),
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn học kỳ thống kê',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final sem in _defaultSemesters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildPillChip(
                          label: _formatSemesterLabel(sem),
                          selected: _selectedAcademicSemester == sem,
                          accentColor: school.accentColor,
                          onTap: () {
                            if (_selectedAcademicSemester == sem) {
                              return;
                            }
                            _selectedAcademicSemester = sem;
                            _reload(school);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildInfoBanner(
          context,
          icon: Icons.info_outline_rounded,
          color: school.accentColor,
          text:
              'Dữ liệu lấy từ API thống kê kết quả học tập (/dkmh/w-inketquahoctap) cho học kỳ $_selectedAcademicSemester.',
        ),
        const SizedBox(height: 12),
        LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              for (var i = 0; i < metrics.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          metrics[i].key,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      Text(
                        metrics[i].value,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: school.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < metrics.length - 1) const Divider(height: 1),
              ],
            ],
          ),
        ),
        if (summary.note.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildInfoBanner(
            context,
            icon: Icons.notes_rounded,
            color: const Color(0xFFD97706),
            text: summary.note,
          ),
        ],
        if (summary.rawItems.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Chi tiết dữ liệu (${summary.rawItems.length})',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
          ),
          const SizedBox(height: 8),
          for (final item in summary.rawItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildRawMapCard(context, school, item),
            ),
        ],
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 3. CHƯƠNG TRÌNH ĐÀO TẠO
  // -------------------------------------------------------------------------

  Widget _buildCurriculumView(
    BuildContext context,
    UniversityProfile school,
    CurriculumResponse data,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (!_initializedCurriculumExpand && data.semesters.isNotEmpty) {
      _initializedCurriculumExpand = true;
      _expandedCurriculumSemesters.add(data.semesters.first.semesterCode);
    }

    final ratio = data.computedTotalCredits > 0
        ? (data.computedPassedCredits / data.computedTotalCredits)
            .clamp(0.0, 1.0)
        : 0.0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildPillChip(
                      label: 'Kế hoạch',
                      selected: _curriculumPlanType == 1,
                      accentColor: school.accentColor,
                      centerLabel: true,
                      onTap: () {
                        if (_curriculumPlanType == 1) {
                          return;
                        }
                        _curriculumPlanType = 1;
                        _initializedCurriculumExpand = false;
                        _expandedCurriculumSemesters.clear();
                        _reload(school);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildPillChip(
                      label: 'Thực hiện',
                      selected: _curriculumPlanType == 2,
                      accentColor: school.accentColor,
                      centerLabel: true,
                      onTap: () {
                        if (_curriculumPlanType == 2) {
                          return;
                        }
                        _curriculumPlanType = 2;
                        _initializedCurriculumExpand = false;
                        _expandedCurriculumSemesters.clear();
                        _reload(school);
                      },
                    ),
                  ),
                ],
              ),
              if (data.majors.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  data.majors.first.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'Mã ngành: ${data.majors.first.code}',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Đã đạt: ${_formatCredits(data.computedPassedCredits)} / ${_formatCredits(data.computedTotalCredits)} TC',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    'Đã học: ${_formatCredits(data.computedStudiedCredits)} TC',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: school.accentColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 8,
                  color: const Color(0xFF16A34A),
                  backgroundColor:
                      scheme.onSurfaceVariant.withValues(alpha: 0.16),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      MapEntry(_CurriculumFilter.all, 'Tất cả'),
                      MapEntry(_CurriculumFilter.mandatory, 'Bắt buộc'),
                      MapEntry(_CurriculumFilter.elective, 'Tự chọn'),
                      MapEntry(_CurriculumFilter.passed, 'Đã đạt'),
                      MapEntry(_CurriculumFilter.notPassed, 'Chưa đạt'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildPillChip(
                          label: entry.value,
                          selected: _curriculumFilter == entry.key,
                          accentColor: school.accentColor,
                          onTap: () =>
                              setState(() => _curriculumFilter = entry.key),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (data.semesters.isEmpty)
          _buildEmptyCard(context, 'Chưa có dữ liệu chương trình đào tạo.')
        else
          for (final semester in data.semesters) ...[
            _buildCurriculumSemesterCard(context, school, semester),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildCurriculumSemesterCard(
    BuildContext context,
    UniversityProfile school,
    CurriculumSemester semester,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = semester.realCourses.where((c) {
      return switch (_curriculumFilter) {
        _CurriculumFilter.all => true,
        _CurriculumFilter.mandatory => c.isMandatory,
        _CurriculumFilter.elective => !c.isMandatory,
        _CurriculumFilter.passed => c.isPassed,
        _CurriculumFilter.notPassed => !c.isPassed,
      };
    }).toList();

    if (filtered.isEmpty) {
      return const SizedBox.shrink();
    }

    final semKey = '${semester.semesterCode}_${semester.semesterName}';
    final isExpanded = _expandedCurriculumSemesters.contains(semKey) ||
        _expandedCurriculumSemesters.contains(semester.semesterCode);
    final semCredits = filtered.fold(0.0, (sum, c) => sum + c.credits);

    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedCurriculumSemesters.remove(semKey);
                  _expandedCurriculumSemesters.remove(semester.semesterCode);
                } else {
                  _expandedCurriculumSemesters.add(semKey);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          semester.semesterName.isEmpty
                              ? 'Học kỳ ${semester.semesterCode}'
                              : semester.semesterName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          '${filtered.length} môn • ${_formatCredits(semCredits)} TC',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const SizedBox(height: 8),
            for (var i = 0; i < filtered.length; i++) ...[
              _buildCurriculumCourseRow(context, school, filtered[i]),
              if (i < filtered.length - 1) const Divider(height: 16),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildCurriculumCourseRow(
    BuildContext context,
    UniversityProfile school,
    CurriculumCourse c,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = c.isPassed
        ? const Color(0xFF16A34A)
        : c.isStudied
            ? const Color(0xFFD97706)
            : scheme.onSurfaceVariant;
    final statusIcon = c.isPassed
        ? Icons.check_circle_rounded
        : c.isStudied
            ? Icons.schedule_rounded
            : Icons.radio_button_unchecked_rounded;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(statusIcon, size: 20, color: statusColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              if (c.englishName.isNotEmpty)
                Text(
                  c.englishName,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildStatusBadge(c.code, school.accentColor),
                  _buildStatusBadge(
                    '${_formatCredits(c.credits)} TC',
                    statusColor,
                  ),
                  _buildStatusBadge(
                    c.isMandatory ? 'Bắt buộc' : 'Tự chọn',
                    c.isMandatory
                        ? const Color(0xFF1D4ED8)
                        : const Color(0xFF64748B),
                  ),
                  if (c.isCore)
                    _buildStatusBadge('Cốt lõi', const Color(0xFF7C3AED)),
                ],
              ),
              if (c.totalPeriods > 0 || c.lessonParts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  c.lessonParts.isNotEmpty
                      ? c.lessonParts
                          .where((p) => p.periods > 0)
                          .map((p) => '${p.name}: ${p.periods} tiết')
                          .join(' • ')
                      : 'Tổng tiết: ${c.totalPeriods}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (c.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Ghi chú: ${c.note}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 4. KẾT QUẢ ĐĂNG KÝ HỌC PHẦN
  // -------------------------------------------------------------------------

  Widget _buildRegistrationView(
    BuildContext context,
    UniversityProfile school,
    RegistrationResultResponse data,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final courses = data.realCourses;
    final confirmations =
        data.items.where((item) => item.isConfirmationRecord).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${courses.length} môn • ${_formatCredits(data.totalCredits)} TC',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _buildStatusBadge(
                    data.isConfirmed ? 'Đã xác nhận' : 'Chưa xác nhận',
                    data.isConfirmed
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFD97706),
                  ),
                ],
              ),
              if (data.minCredits > 0 || data.printedAt != null) ...[
                const SizedBox(height: 6),
                Text(
                  [
                    if (data.minCredits > 0) 'Tối thiểu ${data.minCredits} TC',
                    if (data.printedAt != null)
                      'Cập nhật: ${_formatDateTime(data.printedAt)}',
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (courses.isEmpty)
          _buildEmptyCard(context, 'Chưa có học phần nào được đăng ký.')
        else
          for (final item in courses) ...[
            _buildRegisteredCourseCard(context, school, item),
            const SizedBox(height: 10),
          ],
        for (final confirm in confirmations) ...[
          const SizedBox(height: 4),
          _buildInfoBanner(
            context,
            icon: Icons.verified_outlined,
            color: const Color(0xFF16A34A),
            text:
                '${confirm.courseName} (${confirm.courseCode}) • ${confirm.status.isEmpty ? 'Đã ghi nhận' : confirm.status}${confirm.registeredAt != null ? ' • ${_formatDateTime(confirm.registeredAt)}' : ''}',
          ),
        ],
      ],
    );
  }

  Widget _buildRegisteredCourseCard(
    BuildContext context,
    UniversityProfile school,
    RegisteredCourseItem item,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final cardKey = item.registrationId.isNotEmpty
        ? item.registrationId
        : '${item.courseCode}_${item.groupCode}';
    final expanded = _expandedRegistrationIds.contains(cardKey);
    final hasMoreLines = item.scheduleLines.length > 2;
    final visibleLines = expanded || !hasMoreLines
        ? item.scheduleLines
        : item.scheduleLines.take(2).toList();

    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.courseName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    if (item.englishName.isNotEmpty)
                      Text(
                        item.englishName,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(
                '${_formatCredits(item.credits)} TC',
                school.accentColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (item.courseCode.isNotEmpty)
                _buildStatusBadge(item.courseCode, const Color(0xFF334155)),
              if (item.groupCode.isNotEmpty)
                _buildStatusBadge(
                  'Nhóm ${item.groupCode}',
                  const Color(0xFF0284C7),
                ),
              if (item.status.isNotEmpty)
                _buildStatusBadge(
                  item.status,
                  item.isWithdrawn
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF16A34A),
                ),
              if (item.isWithdrawn)
                _buildStatusBadge('Đã rút môn', const Color(0xFFDC2626)),
            ],
          ),
          if (item.estimatedFee > 0 ||
              item.registeredAt != null ||
              item.examLocation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (item.estimatedFee > 0)
                  'HP tạm tính: ${_formatVnd(item.estimatedFee)}',
                if (item.registeredAt != null)
                  'ĐK: ${_formatDateTime(item.registeredAt)}',
                if (item.examLocation.isNotEmpty) 'Thi: ${item.examLocation}',
              ].join(' • '),
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (visibleLines.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < visibleLines.length; i++) ...[
                    Text(
                      visibleLines[i],
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                    if (i < visibleLines.length - 1) const Divider(height: 10),
                  ],
                  if (hasMoreLines) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () {
                        setState(() {
                          if (expanded) {
                            _expandedRegistrationIds.remove(cardKey);
                          } else {
                            _expandedRegistrationIds.add(cardKey);
                          }
                        });
                      },
                      child: Text(
                        expanded
                            ? 'Thu gọn lịch học'
                            : 'Xem thêm ${item.scheduleLines.length - 2} buổi học',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: school.accentColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 6. KHẢO SÁT ĐÁNH GIÁ
  // -------------------------------------------------------------------------

  Widget _buildSurveyView(
    BuildContext context,
    UniversityProfile school,
    _SurveyPayload payload,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final semesters = payload.semesters;
    final forms = payload.forms;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (semesters.isNotEmpty) ...[
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Học kỳ đánh giá',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final sem in semesters.take(12))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _buildPillChip(
                            label: sem.semesterName,
                            selected:
                                payload.selectedSemester == sem.semesterCode,
                            accentColor: school.accentColor,
                            onTap: () {
                              if (_selectedSurveySemester == sem.semesterCode) {
                                return;
                              }
                              _selectedSurveySemester = sem.semesterCode;
                              _reload(school);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (forms.outOfWindow)
          LiquidGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                const Icon(
                  Icons.event_busy_rounded,
                  size: 46,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Ngoài thời gian khảo sát',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  forms.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else if (forms.items.isEmpty)
          _buildEmptyCard(context, 'Không có phiếu khảo sát trong học kỳ này.')
        else
          for (final item in forms.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LiquidGlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(14),
                onTap: () => _showRawDetailSheet(
                  context,
                  school,
                  item.title,
                  item.raw,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.assignment_outlined,
                      color: school.accentColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          if (item.code.isNotEmpty || item.status.isNotEmpty)
                            Text(
                              [
                                if (item.code.isNotEmpty) item.code,
                                if (item.status.isNotEmpty) item.status,
                              ].join(' • '),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 7. PHIẾU BÁO & NỘP HỌC PHÍ (EDUBILL)
  // -------------------------------------------------------------------------

  Widget _buildEduBillView(
    BuildContext context,
    UniversityProfile school,
    EduBillSummary summary,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final allSlips = [...summary.slips, ...summary.dormSlips];
    final isDemo = ref.watch(isDemoSessionProvider);
    final ExtendedPortalRepository repo =
        widget.repository ?? ref.read(extendedPortalRepositoryProvider);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    summary.isPaymentOpen
                        ? Icons.payments_rounded
                        : Icons.schedule_rounded,
                    color: summary.isPaymentOpen
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFD97706),
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.isPaymentOpen
                              ? 'Đang mở cổng nộp học phí'
                              : 'Chưa mở đợt nộp học phí',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (summary.targetSemester.isNotEmpty)
                          Text(
                            'Kỳ thu: ${summary.targetSemester}',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (summary.statusMessage.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildInfoBanner(
                  context,
                  icon: Icons.info_outline_rounded,
                  color: summary.isPaymentOpen
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFD97706),
                  text: summary.statusMessage,
                ),
              ],
              if (summary.canOpenEduBill) ...[
                const SizedBox(height: 14),
                LiquidGlassButton(
                  label: summary.buttonTitle,
                  icon: Icons.qr_code_2_rounded,
                  color: school.accentColor,
                  onPressed: () => _openWebPortal(
                    school,
                    customUrl: summary.eduBillUrl,
                    title: 'Cổng thanh toán EduBill',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _copyText(
                    context,
                    summary.eduBillUrl,
                    'liên kết EduBill cá nhân',
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Sao chép liên kết EduBill'),
                ),
                const SizedBox(height: 6),
                Text(
                  'Liên kết EduBill gắn với tài khoản cá nhân — không chia sẻ công khai.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (allSlips.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (summary.slips.isNotEmpty) ...[
            const Text(
              'Phiếu báo học phí',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            for (final slip in summary.slips)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildEduBillSlipCard(context, school, slip),
              ),
          ],
          if (summary.dormSlips.isNotEmpty) ...[
            const SizedBox(height: 6),
            const Text(
              'Phiếu báo ký túc xá',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            for (final slip in summary.dormSlips)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildEduBillSlipCard(context, school, slip),
              ),
          ],
        ],
        if (!isDemo)
          ElectronicInvoiceSection(
            service: ElectronicInvoiceService(
              repo.dioClient,
              listUrl: school.fullApiUrl(TnutConfig.electronicInvoiceListPath),
              downloadVnptUrl: school.fullApiUrl(
                TnutConfig.electronicInvoiceDownloadVnptPath,
              ),
            ),
            accentColor: school.accentColor,
            onSavePdfBytes: ElectronicInvoiceFileHelper.savePdfBytes,
            onOpenLocalPdf: ElectronicInvoiceFileHelper.openLocalPdf,
            onOpenUrl: ElectronicInvoiceFileHelper.openUrl,
            refreshTrigger: _invoiceRefreshTick,
            margin: const EdgeInsets.only(top: 12),
          )
        else if (allSlips.isEmpty) ...[
          const SizedBox(height: 12),
          _buildEmptyCard(context, 'Hiện không có phiếu báo học phí.'),
        ],
      ],
    );
  }

  Widget _buildEduBillSlipCard(
    BuildContext context,
    UniversityProfile school,
    EduBillSlip slip,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slip.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (slip.id.isNotEmpty) '#${slip.id}',
                    if (slip.status.isNotEmpty) slip.status,
                    if (slip.dueDate.isNotEmpty) 'Hạn: ${slip.dueDate}',
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatVnd(slip.amount),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: school.accentColor,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 8. KẾT QUẢ ĐIỂM DANH
  // -------------------------------------------------------------------------

  Widget _buildAttendanceView(
    BuildContext context,
    UniversityProfile school,
    AttendanceResponse data,
  ) {
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn học kỳ điểm danh',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final sem in _defaultSemesters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildPillChip(
                          label: _formatSemesterLabel(sem),
                          selected: _selectedAttendanceSemester == sem,
                          accentColor: school.accentColor,
                          onTap: () {
                            if (_selectedAttendanceSemester == sem) {
                              return;
                            }
                            _selectedAttendanceSemester = sem;
                            _expandedAttendanceCodes.clear();
                            _reload(school);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (data.byCourse.isEmpty)
          _buildEmptyCard(
            context,
            'Chưa có dữ liệu điểm danh trong học kỳ $_selectedAttendanceSemester.',
          )
        else
          for (final course in data.byCourse) ...[
            _buildAttendanceCourseCard(context, school, course, scheme),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _buildAttendanceCourseCard(
    BuildContext context,
    UniversityProfile school,
    AttendanceCourseSummary course,
    ColorScheme scheme,
  ) {
    final key =
        course.courseCode.isNotEmpty ? course.courseCode : course.courseName;
    final expanded = _expandedAttendanceCodes.contains(key);
    final rate = course.attendanceRate.clamp(0.0, 100.0);
    final rateColor = rate >= 80
        ? const Color(0xFF16A34A)
        : rate >= 50
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626);

    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() {
                if (expanded) {
                  _expandedAttendanceCodes.remove(key);
                } else {
                  _expandedAttendanceCodes.add(key);
                }
              });
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            course.courseName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          if (course.courseCode.isNotEmpty)
                            Text(
                              course.courseCode,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _buildStatusBadge(
                      '${rate.toStringAsFixed(rate.truncateToDouble() == rate ? 0 : 1)}%',
                      rateColor,
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: rate / 100.0,
                    minHeight: 7,
                    color: rateColor,
                    backgroundColor:
                        scheme.onSurfaceVariant.withValues(alpha: 0.16),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Đi học: ${course.attendedPeriods} / ${course.totalCoursePeriods} tiết • ${course.sessions.length} buổi ghi nhận',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (course.lecturerName.isNotEmpty ||
              course.lecturerPhone.isNotEmpty ||
              course.lecturerEmail.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (course.lecturerName.isNotEmpty)
                  Text(
                    'GV: ${course.lecturerName}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (course.lecturerPhone.isNotEmpty)
                  InkWell(
                    onTap: () => _copyText(
                      context,
                      course.lecturerPhone,
                      'số điện thoại giảng viên',
                    ),
                    child: _buildStatusBadge(
                      course.lecturerPhone,
                      school.accentColor,
                    ),
                  ),
                if (course.lecturerEmail.isNotEmpty)
                  InkWell(
                    onTap: () => _copyText(
                      context,
                      course.lecturerEmail,
                      'email giảng viên',
                    ),
                    child: _buildStatusBadge(
                      course.lecturerEmail,
                      const Color(0xFF0284C7),
                    ),
                  ),
              ],
            ),
          ],
          if (expanded) ...[
            const Divider(height: 18),
            for (var i = 0; i < course.sessions.length; i++) ...[
              _buildAttendanceSessionRow(context, course.sessions[i]),
              if (i < course.sessions.length - 1) const Divider(height: 14),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildAttendanceSessionRow(
    BuildContext context,
    AttendanceSession session,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final endPeriod = session.periodCount > 0
        ? session.startPeriod + session.periodCount - 1
        : session.startPeriod;
    final statusColor =
        session.isPresent ? const Color(0xFF16A34A) : const Color(0xFFDC2626);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  if (session.studyDate != null)
                    _formatDateTime(session.studyDate, withTime: false),
                  if (session.startPeriod > 0)
                    'Tiết ${session.startPeriod}–$endPeriod',
                  if (session.room.isNotEmpty) 'Phòng ${session.room}',
                ].join(' • '),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (session.checkedAtText.isNotEmpty)
                Text(
                  'Điểm danh: ${session.checkedAtText}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (session.lessonContent.isNotEmpty)
                Text(
                  'Nội dung: ${session.lessonContent}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _buildStatusBadge(
          session.isPresent ? 'Có mặt' : 'Vắng không phép',
          statusColor,
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // HELPER WIDGETS
  // -------------------------------------------------------------------------

  Widget _buildRawMapCard(
    BuildContext context,
    UniversityProfile school,
    Map<String, dynamic> map,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final entries = map.entries
        .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
        .take(12)
        .toList();
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    return LiquidGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      entries[i].key,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${entries[i].value}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: school.accentColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i < entries.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  Future<void> _showRawDetailSheet(
    BuildContext context,
    UniversityProfile school,
    String title,
    Map<String, dynamic> raw,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final entries = raw.entries
        .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
        .toList();

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.72,
            ),
            child: LiquidGlassCard(
              borderRadius: 26,
              blur: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (entries.isEmpty)
                    const Text('Không có thông tin chi tiết bổ sung.')
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: entries.length,
                        separatorBuilder: (_, __) => const Divider(height: 12),
                        itemBuilder: (_, i) => Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 115,
                              child: Text(
                                entries[i].key,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: SelectableText(
                                '${entries[i].value}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: school.accentColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: const Text('Đóng'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPillChip({
    required String label,
    required bool selected,
    required Color accentColor,
    required VoidCallback onTap,
    bool centerLabel = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        alignment: centerLabel ? Alignment.center : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.18)
              : scheme.onSurfaceVariant.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accentColor.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accentColor : scheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildInfoBanner(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard(BuildContext context, String message) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(
            Icons.inbox_rounded,
            size: 40,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
