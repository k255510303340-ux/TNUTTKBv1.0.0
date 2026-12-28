// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';

class _HubFeature {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool hasNativeEndpoint;

  const _HubFeature({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.hasNativeEndpoint,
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final school =
        ref.watch(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;
    final ep = school.endpoints;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    String subFor(String id) => ep.pathForModule(id).trim().isNotEmpty
        ? 'API native'
        : 'Native • Gắn API';

    final features = <_HubFeature>[
      _HubFeature(
        id: 'news',
        title: 'Thông báo & Tin tức',
        subtitle: subFor('news'),
        icon: Icons.campaign_outlined,
        color: const Color(0xFF2563EB),
        hasNativeEndpoint: ep.pathForModule('news').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'profile',
        title: 'Hồ sơ sinh viên',
        subtitle: subFor('profile'),
        icon: Icons.person_outline_rounded,
        color: const Color(0xFF0D9488),
        hasNativeEndpoint: ep.pathForModule('profile').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'curriculum',
        title: 'Chương trình đào tạo',
        subtitle: subFor('curriculum'),
        icon: Icons.menu_book_outlined,
        color: const Color(0xFF7C3AED),
        hasNativeEndpoint: ep.pathForModule('curriculum').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'registration',
        title: 'Đăng ký học phần',
        subtitle: subFor('registration'),
        icon: Icons.app_registration_rounded,
        color: const Color(0xFFEA580C),
        hasNativeEndpoint: ep.pathForModule('registration').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'training_points',
        title: 'Điểm rèn luyện',
        subtitle: subFor('training_points'),
        icon: Icons.stars_outlined,
        color: const Color(0xFF16A34A),
        hasNativeEndpoint:
            ep.pathForModule('training_points').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'survey',
        title: 'Khảo sát đánh giá',
        subtitle: subFor('survey'),
        icon: Icons.rate_review_outlined,
        color: const Color(0xFFDB2777),
        hasNativeEndpoint: ep.pathForModule('survey').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'receipts',
        title: 'Hóa đơn & Công nợ',
        subtitle: subFor('receipts'),
        icon: Icons.receipt_long_outlined,
        color: const Color(0xFF0284C7),
        hasNativeEndpoint: ep.pathForModule('receipts').trim().isNotEmpty,
      ),
      _HubFeature(
        id: 'one_stop',
        title: 'Một cửa hành chính',
        subtitle: subFor('one_stop'),
        icon: Icons.support_agent_outlined,
        color: const Color(0xFF64748B),
        hasNativeEndpoint: ep.pathForModule('one_stop').trim().isNotEmpty,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
      children: [
        LiquidGlassCard(
          padding: const EdgeInsets.all(14),
          borderRadius: 22,
          onTap: () => _openSchoolManager(context),
          child: Row(
            children: [
              CircleAvatar(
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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Tiện ích cổng trường (Native)',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: features.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 128,
          ),
          itemBuilder: (ctx, i) {
            final f = features[i];
            return LiquidGlassCard(
              borderRadius: 22,
              padding: const EdgeInsets.all(14),
              onTap: () => onOpenWebFeature?.call(school, f.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: f.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(f.icon, color: f.color, size: 20),
                      ),
                      const Spacer(),
                      Icon(
                        f.hasNativeEndpoint
                            ? Icons.check_circle_rounded
                            : Icons.tune_rounded,
                        size: 16,
                        color: f.hasNativeEndpoint
                            ? const Color(0xFF16A34A)
                            : scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        f.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: f.hasNativeEndpoint
                              ? const Color(0xFF16A34A)
                              : scheme.onSurfaceVariant,
                          fontWeight: f.hasNativeEndpoint
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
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
