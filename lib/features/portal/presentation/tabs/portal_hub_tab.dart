// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/graduation_review_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/prerequisites_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/semester_schedule_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/course_withdrawal_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/feedback_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/wishlist_registration_page.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/extended_feature_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/certificate_registration_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/dormitory_page.dart';

class _HubFeature {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HubFeature({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _HubSection {
  final String title;
  final List<_HubFeature> items;

  const _HubSection({
    required this.title,
    required this.items,
  });
}

class PortalHubTab extends ConsumerWidget {
  final VoidCallback onSwitchSchoolOrLogout;
  final void Function(UniversityProfile school, String featureId)?
      onOpenWebFeature;

  const PortalHubTab({
    super.key,
    required this.onSwitchSchoolOrLogout,
    this.onOpenWebFeature,
  });

  void _openSchoolManager(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _SchoolManagerSheet(),
    );
  }

  void _pushPage(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Widget _buildSection(
    BuildContext context,
    _HubSection section,
    bool isDark,
  ) {
    final scheme = Theme.of(context).colorScheme;
    const crossAxisCount = 4;
    const crossSpacing = 6.0;
    const rowSpacing = 12.0;
    final rowCount = (section.items.length / crossAxisCount).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            section.title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        LiquidGlassCard(
          borderRadius: 28,
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final cellWidth =
                  (constraints.maxWidth - crossSpacing * (crossAxisCount - 1)) /
                      crossAxisCount;
              final iconSize = (cellWidth * 0.78).clamp(52.0, 60.0);
              final iconRadius = iconSize * 0.28;
              final glyphSize = (iconSize * 0.50).roundToDouble();

              Widget buildItem(_HubFeature f) {
                final glyphColor = isDark
                    ? Color.lerp(f.color, Colors.white, 0.20) ?? f.color
                    : f.color;

                return Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(iconRadius + 2),
                    onTap: f.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 1,
                        vertical: 2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: iconSize,
                            height: iconSize,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(iconRadius),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isDark
                                    ? [
                                        f.color.withValues(alpha: 0.34),
                                        f.color.withValues(alpha: 0.16),
                                      ]
                                    : [
                                        f.color.withValues(alpha: 0.18),
                                        f.color.withValues(alpha: 0.08),
                                      ],
                              ),
                              border: Border.all(
                                width: 0.9,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.18)
                                    : f.color.withValues(alpha: 0.24),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: f.color.withValues(
                                    alpha: isDark ? 0.22 : 0.14,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              f.icon,
                              color: glyphColor,
                              size: glyphSize,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            f.title,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.2,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                              letterSpacing: -0.1,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int r = 0; r < rowCount; r++) ...[
                    if (r > 0) const SizedBox(height: rowSpacing),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (int c = 0; c < crossAxisCount; c++) ...[
                          if (c > 0) const SizedBox(width: crossSpacing),
                          Expanded(
                            child: (r * crossAxisCount + c) <
                                    section.items.length
                                ? buildItem(
                                    section.items[r * crossAxisCount + c],
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final school =
        ref.watch(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    final sections = <_HubSection>[
      _HubSection(
        title: 'Học tập',
        items: [
          _HubFeature(
            title: 'Chương trình ĐT',
            icon: Icons.menu_book_rounded,
            color: const Color(0xFF7C3AED),
            onTap: () => onOpenWebFeature?.call(school, 'curriculum'),
          ),
          _HubFeature(
            title: 'Đăng ký HP',
            icon: Icons.app_registration_rounded,
            color: const Color(0xFFEA580C),
            onTap: () => onOpenWebFeature?.call(school, 'registration'),
          ),
          _HubFeature(
            title: 'Điểm danh',
            icon: Icons.fact_check_rounded,
            color: const Color(0xFF16A34A),
            onTap: () => onOpenWebFeature?.call(school, 'attendance'),
          ),
          _HubFeature(
            title: 'Khảo sát',
            icon: Icons.rate_review_rounded,
            color: const Color(0xFFDB2777),
            onTap: () => onOpenWebFeature?.call(school, 'survey'),
          ),
          _HubFeature(
            title: 'TKB học kỳ',
            icon: Icons.date_range_rounded,
            color: const Color(0xFF2563EB),
            onTap: () => _pushPage(context, const SemesterSchedulePage()),
          ),
          _HubFeature(
            title: 'Môn tiên quyết',
            icon: Icons.account_tree_rounded,
            color: const Color(0xFF0D9488),
            onTap: () => _pushPage(context, const PrerequisitesPage()),
          ),
          _HubFeature(
            title: 'Xét tốt nghiệp',
            icon: Icons.workspace_premium_rounded,
            color: const Color(0xFF9333EA),
            onTap: () => _pushPage(context, const GraduationReviewPage()),
          ),
          _HubFeature(
            title: 'ĐK nguyện vọng',
            icon: Icons.playlist_add_rounded,
            color: const Color(0xFFD97706),
            onTap: () => _pushPage(context, const WishlistRegistrationPage()),
          ),
          _HubFeature(
            title: 'Rút môn học đã đăng ký',
            icon: Icons.remove_circle_outline_rounded,
            color: const Color(0xFFDC2626),
            onTap: () => _pushPage(context, const CourseWithdrawalPage()),
          ),
          _HubFeature(
            title: 'Đăng ký thi lại',
            icon: Icons.replay_rounded,
            color: const Color(0xFF9333EA),
            onTap: () => _pushPage(
              context,
              ExtendedFeaturePage(
                school: school,
                featureId: 'registration',
                initialRetakeOnly: true,
                customTitle: 'Đăng ký thi lại',
              ),
            ),
          ),
        ],
      ),
      _HubSection(
        title: 'Sinh viên & Tiện ích',
        items: [
          _HubFeature(
            title: 'Thông báo',
            icon: Icons.campaign_rounded,
            color: const Color(0xFF2563EB),
            onTap: () => onOpenWebFeature?.call(school, 'news'),
          ),
          _HubFeature(
            title: 'Hồ sơ SV',
            icon: Icons.person_rounded,
            color: const Color(0xFF0D9488),
            onTap: () => onOpenWebFeature?.call(school, 'profile'),
          ),
          _HubFeature(
            title: 'Hóa đơn',
            icon: Icons.receipt_long_rounded,
            color: const Color(0xFF0284C7),
            onTap: () => onOpenWebFeature?.call(school, 'receipts'),
          ),
          _HubFeature(
            title: 'Rèn luyện',
            icon: Icons.emoji_events_rounded,
            color: const Color(0xFFF59E0B),
            onTap: () => PortalQuickLauncher.openTrainingActivity(
              context: context,
              ref: ref,
              school: school,
              accentColor: const Color(0xFFF59E0B),
            ),
          ),
          _HubFeature(
            title: 'Gửi ý kiến',
            icon: Icons.feedback_rounded,
            color: const Color(0xFF4F46E5),
            onTap: () => _pushPage(context, const FeedbackPage()),
          ),
          _HubFeature(
            title: 'Giấy chứng nhận',
            icon: Icons.description_outlined,
            color: const Color(0xFF0EA5E9),
            onTap: () => _pushPage(context, const CertificateRegistrationPage()),
          ),
          _HubFeature(
            title: 'Ký túc xá',
            icon: Icons.bed_rounded,
            color: const Color(0xFF059669),
            onTap: () => _pushPage(context, const DormitoryPage()),
          ),
        ],
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 104),
      children: [
        LiquidGlassCard(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          borderRadius: 26,
          onTap: () => _openSchoolManager(context),
          child: Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: school.accentColor,
                child: Text(
                  school.shortName.characters.take(2).toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          school.shortName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: school.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Đổi / Thêm',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: school.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      school.normalizedBaseUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isDark ? 'Giao diện sáng' : 'Giao diện tối',
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
                onPressed: () {
                  ref.read(glassThemeModeProvider.notifier).state =
                      isDark ? ThemeMode.light : ThemeMode.dark;
                },
              ),
              IconButton(
                tooltip: 'Quản lý trường học',
                icon: const Icon(Icons.swap_horiz_rounded),
                onPressed: () => _openSchoolManager(context),
              ),
            ],
          ),
        ),
        for (final section in sections) ...[
          const SizedBox(height: 14),
          _buildSection(context, section, isDark),
        ],
      ],
    );
  }
}

class _SchoolManagerSheet extends ConsumerStatefulWidget {
  const _SchoolManagerSheet();

  @override
  ConsumerState<_SchoolManagerSheet> createState() =>
      _SchoolManagerSheetState();
}

class _SchoolManagerSheetState extends ConsumerState<_SchoolManagerSheet> {
  final _searchCtrl = TextEditingController();
  final _shortCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  PortalBackendType _type = PortalBackendType.aqtechEdusoft;
  bool _adding = false;
  String _query = '';
  String? _error;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _shortCtrl.dispose();
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSchool() async {
    final shortName = _shortCtrl.text.trim();
    final fullName = _nameCtrl.text.trim();
    final rawUrl = _urlCtrl.text.trim();
    if (shortName.isEmpty || fullName.isEmpty || rawUrl.isEmpty) {
      setState(() => _error = 'Nhập đủ mã trường, tên trường và URL cổng.');
      return;
    }
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme || !uri.host.contains('.')) {
      setState(
          () => _error = 'URL chưa hợp lệ (VD: https://portal.truong.edu.vn).');
      return;
    }

    await ref.read(multiSchoolProvider.notifier).addCustomSchool(
          shortName: shortName,
          fullName: fullName,
          baseUrl: rawUrl,
          backendType: _type,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiSchoolProvider);
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final q = _query.trim().toLowerCase();
    final filtered = state.schools.where((s) {
      if (q.isEmpty) return true;
      return s.shortName.toLowerCase().contains(q) ||
          s.fullName.toLowerCase().contains(q) ||
          s.baseUrl.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _adding ? 'Thêm trường đại học mới' : 'Quản lý đa trường',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _adding = !_adding;
                      _error = null;
                    }),
                    icon: Icon(
                        _adding ? Icons.arrow_back_rounded : Icons.add_rounded),
                    label: Text(_adding ? 'Danh sách' : 'Thêm trường'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_adding) ...[
                LiquidGlassTextField(
                  controller: _shortCtrl,
                  hintText: 'Mã viết tắt (VD: HUST, NEU, PTIT)',
                  prefixIcon: Icons.badge_outlined,
                ),
                const SizedBox(height: 10),
                LiquidGlassTextField(
                  controller: _nameCtrl,
                  hintText: 'Tên đầy đủ của trường',
                  prefixIcon: Icons.school_rounded,
                ),
                const SizedBox(height: 10),
                LiquidGlassTextField(
                  controller: _urlCtrl,
                  hintText: 'https://portal.truong.edu.vn',
                  prefixIcon: Icons.public_rounded,
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 10),
                SegmentedButton<PortalBackendType>(
                  segments: const [
                    ButtonSegment(
                      value: PortalBackendType.aqtechEdusoft,
                      label: Text('AQTech / Edusoft'),
                    ),
                    ButtonSegment(
                      value: PortalBackendType.webPortalOnly,
                      label: Text('Cổng Web / SSO'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(color: scheme.error, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 14),
                LiquidGlassButton(
                  label: 'Lưu & chuyển sang trường này',
                  icon: Icons.check_circle_rounded,
                  onPressed: _saveSchool,
                ),
              ] else ...[
                LiquidGlassTextField(
                  controller: _searchCtrl,
                  hintText: 'Tìm mã trường, tên trường hoặc URL...',
                  prefixIcon: Icons.search_rounded,
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 12),
                for (final school in filtered)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: school.accentColor,
                      child: Text(
                        school.shortName.characters.take(2).toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      school.shortName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${school.fullName}\n${school.normalizedBaseUrl}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (school.id == state.activeSchool?.id)
                          Icon(Icons.check_circle_rounded,
                              color: school.accentColor),
                        if (school.isCustom)
                          IconButton(
                            tooltip: 'Xóa trường tùy chỉnh',
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 20),
                            onPressed: () => ref
                                .read(multiSchoolProvider.notifier)
                                .removeCustomSchool(school.id),
                          ),
                      ],
                    ),
                    onTap: () async {
                      await ref
                          .read(multiSchoolProvider.notifier)
                          .selectSchool(school);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
