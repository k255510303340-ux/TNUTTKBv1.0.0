import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/core/theme/liquid_glass_taskbar.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/extended_feature_page.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/presentation/tabs/exam_tab.dart';
import 'package:tnut_student_app/features/portal/presentation/tabs/grade_tab.dart';
import 'package:tnut_student_app/features/portal/presentation/tabs/portal_hub_tab.dart';
import 'package:tnut_student_app/features/portal/presentation/tabs/schedule_tab.dart';
import 'package:tnut_student_app/features/portal/presentation/tabs/tuition_tab.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const String _tnutAiChatUrl =
      'https://chat.tnut.edu.vn/chat/01a27c74-5ae3-7e1c-b829-11926a49f792?lang=vi';

  int _index = 0;

  // Chỉ khởi tạo tab khi người dùng mở lần đầu, sau đó giữ sống trong IndexedStack
  final Set<int> _activatedTabs = {0};

  static const _titles = [
    'Thời khóa biểu',
    'Lịch thi',
    'Học phí',
    'Điểm học tập',
    'Mở rộng',
  ];

  static const _navItems = <LiquidGlassTaskbarItem>[
    LiquidGlassTaskbarItem(
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
      label: 'TKB',
    ),
    LiquidGlassTaskbarItem(
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
      label: 'Lịch thi',
    ),
    LiquidGlassTaskbarItem(
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments_rounded,
      label: 'Học phí',
    ),
    LiquidGlassTaskbarItem(
      icon: Icons.school_outlined,
      selectedIcon: Icons.school_rounded,
      label: 'Điểm',
    ),
    LiquidGlassTaskbarItem(
      icon: Icons.apps_outlined,
      selectedIcon: Icons.apps_rounded,
      label: 'Mở rộng',
    ),
  ];

  void _onSelectTab(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _activatedTabs.add(i);
    });
  }

  void _refreshAll() {
    ref.invalidate(semestersProvider);
    ref.invalidate(schedulesProvider);
    ref.invalidate(examsProvider);
    ref.invalidate(tuitionsProvider);
    ref.invalidate(gradesProvider);
    ref.invalidate(gradeOverviewProvider);
    ref.invalidate(eduBillProvider);
    ref.invalidate(unreadNoticeCountProvider);
  }

  Future<void> _openTnutAiChat() async {
    final uri = Uri.parse(_tnutAiChatUrl);
    var launched = false;

    if (kIsWeb) {
      try {
        launched = await launchUrl(uri, webOnlyWindowName: '_blank');
      } catch (_) {}
    } else {
      try {
        launched = await launchUrl(
          uri,
          mode: LaunchMode.inAppBrowserView,
        );
      } catch (_) {}

      if (!launched) {
        try {
          launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {}
      }
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể mở Trợ lý AI TNUT trên thiết bị này.'),
        ),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final activeSchool =
        ref.read(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: Text(
          'Thoát khỏi tài khoản sinh viên ${activeSchool.shortName} hiện tại?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      ref.invalidate(selectedSemesterProvider);
      _refreshAll();
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  void _openFeature(UniversityProfile school, String featureId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExtendedFeaturePage(
          school: school,
          featureId: featureId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final activeSchool = ref.watch(activeSchoolProvider);
    final isTnut =
        activeSchool.normalizedBaseUrl.toLowerCase().contains('tnut.edu.vn');
    final semesters =
        ref.watch(semestersProvider.select((a) => a.value)) ?? const [];
    final activeCode =
        ref.watch(effectiveSemesterProvider.select((a) => a.value));

    final safeActiveCode =
        (activeCode != null && semesters.any((e) => e.code == activeCode))
            ? activeCode
            : (semesters.isNotEmpty ? semesters.first.code : null);

    // Hiển thị ở TKB và Lịch thi (tab Điểm đã có bộ lọc riêng)
    final showSemesterPicker =
        semesters.isNotEmpty && (_index == 0 || _index == 1);

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Thanh tiêu đề Liquid Glass nổi (cố định nên bật blur nhẹ)
            RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: LiquidGlassCard(
                  borderRadius: 24,
                  blur: 12,
                  enableBlur: true,
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _titles[_index],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                            ),
                            if (user != null)
                              Text(
                                '${user.fullName} • ${user.studentId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                      if (isTnut)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Tooltip(
                            message: 'Trợ lý AI TNUT',
                            child: Material(
                              color: scheme.primary.withValues(
                                alpha: isDark ? 0.24 : 0.12,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _openTnutAiChat,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 16,
                                        color: scheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'AI',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: 'Tải lại',
                        onPressed: _refreshAll,
                      ),
                      IconButton(
                        icon: const Icon(Icons.logout_rounded),
                        tooltip: 'Đổi trường / Đăng xuất',
                        onPressed: _confirmLogout,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bộ chọn học kỳ dạng kính (mặc định theo kỳ hiện hành từ API)
            if (showSemesterPicker)
              RepaintBoundary(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: LiquidGlassCard(
                    borderRadius: 18,
                    blur: 12,
                    enableBlur: true,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('semester_$safeActiveCode'),
                      initialValue: safeActiveCode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Chọn học kỳ',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 2),
                      ),
                      items: [
                        for (final s in semesters)
                          DropdownMenuItem(
                            value: s.code,
                            child: Text(
                              s.isCurrent ? '${s.name} (Hiện tại)' : s.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (code) {
                        if (code != null) {
                          ref.read(selectedSemesterProvider.notifier).state =
                              code;
                        }
                      },
                    ),
                  ),
                ),
              ),

            Expanded(
              child: RepaintBoundary(
                child: IndexedStack(
                  index: _index,
                  children: [
                    _activatedTabs.contains(0)
                        ? const ScheduleTab()
                        : const SizedBox.shrink(),
                    _activatedTabs.contains(1)
                        ? const ExamTab()
                        : const SizedBox.shrink(),
                    _activatedTabs.contains(2)
                        ? const TuitionTab()
                        : const SizedBox.shrink(),
                    _activatedTabs.contains(3)
                        ? const GradeTab()
                        : const SizedBox.shrink(),
                    _activatedTabs.contains(4)
                        ? PortalHubTab(
                            onSwitchSchoolOrLogout: _confirmLogout,
                            onOpenWebFeature: _openFeature,
                          )
                        : const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: RepaintBoundary(
        child: LiquidGlassTaskbar(
          currentIndex: _index,
          items: _navItems,
          onTap: _onSelectTab,
        ),
      ),
    );
  }
}
