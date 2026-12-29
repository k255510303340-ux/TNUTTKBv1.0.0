// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase1_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class SemesterSchedulePage extends ConsumerStatefulWidget {
  const SemesterSchedulePage({super.key});

  @override
  ConsumerState<SemesterSchedulePage> createState() =>
      _SemesterSchedulePageState();
}

class _SemesterSchedulePageState extends ConsumerState<SemesterSchedulePage> {
  static const _accent = Color(0xFF2563EB);
  final _searchCtrl = TextEditingController();
  String? _pickedSemester;
  String _query = '';
  bool _groupByCourse = true;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesQuery(SemesterScheduleEntry e, String q) {
    if (q.isEmpty) return true;
    return e.tenMon.toLowerCase().contains(q) ||
        e.maMon.toLowerCase().contains(q) ||
        e.phong.toLowerCase().contains(q) ||
        e.gv.toLowerCase().contains(q) ||
        e.nhomTo.toLowerCase().contains(q) ||
        e.tenLop.toLowerCase().contains(q);
  }

  String _formatCredits(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final semesters =
        ref.watch(semestersProvider.select((a) => a.value)) ?? const [];
    final defaultCode =
        ref.watch(effectiveSemesterProvider.select((a) => a.value));
    final activeCode = (_pickedSemester != null &&
            semesters.any((s) => s.code == _pickedSemester))
        ? _pickedSemester
        : (defaultCode ?? (semesters.isNotEmpty ? semesters.first.code : null));

    final scheme = Theme.of(context).colorScheme;
    final asyncData = activeCode != null
        ? ref.watch(semesterScheduleProvider(activeCode))
        : null;

    return Scaffold(
      body: LiquidGlassBackground(
        accentColor: _accent,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: LiquidGlassCard(
                  borderRadius: 999,
                  blur: 12,
                  enableBlur: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Quay lại',
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Expanded(
                        child: Text(
                          'Thời khóa biểu học kỳ',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (activeCode != null)
                        IconButton(
                          tooltip: 'Tải lại',
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () => ref.invalidate(
                            semesterScheduleProvider(activeCode),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'TKB học kỳ (Web)',
                          targetRoute: '/#/tkb-hocky',
                          accentColor: _accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (semesters.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: LiquidGlassCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('tkb_hk_$activeCode'),
                      initialValue: activeCode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Học kỳ',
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
                      onChanged: (v) {
                        if (v != null) setState(() => _pickedSemester = v);
                      },
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: LiquidGlassTextField(
                        controller: _searchCtrl,
                        hintText: 'Tìm môn, mã môn, phòng, GV...',
                        prefixIcon: Icons.search_rounded,
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: true, label: Text('Môn')),
                        ButtonSegment(value: false, label: Text('Thứ')),
                      ],
                      selected: {_groupByCourse},
                      onSelectionChanged: (s) =>
                          setState(() => _groupByCourse = s.first),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: activeCode == null || asyncData == null
                    ? const Center(child: CircularProgressIndicator())
                    : asyncData.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: LiquidGlassCard(
                              borderRadius: 22,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 40,
                                    color: scheme.error,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Không tải được TKB học kỳ:\n$err',
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  LiquidGlassButton(
                                    label: 'Thử lại',
                                    icon: Icons.refresh_rounded,
                                    color: _accent,
                                    onPressed: () => ref.invalidate(
                                      semesterScheduleProvider(activeCode),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        data: (data) => _buildContent(
                          context,
                          data,
                          activeCode,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    SemesterScheduleResponse data,
    String activeCode,
  ) {
    final q = _query.trim().toLowerCase();
    final filteredEntries =
        data.entries.where((e) => _matchesQuery(e, q)).toList();
    final filteredGroups = data.groups
        .where((g) => g.entries.any((e) => _matchesQuery(e, q)))
        .toList();

    return RefreshIndicator(
      onRefresh: () async {
        final _ =
            await ref.refresh(semesterScheduleProvider(activeCode).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatPill(
                icon: Icons.menu_book_outlined,
                label: '${data.groups.length} môn',
                color: _accent,
              ),
              _StatPill(
                icon: Icons.stars_outlined,
                label: '${_formatCredits(data.totalCredits)} tín chỉ',
                color: const Color(0xFF0D9488),
              ),
              _StatPill(
                icon: Icons.event_repeat_outlined,
                label: '${data.entries.length} đợt lịch',
                color: const Color(0xFF7C3AED),
              ),
            ],
          ),
          if (data.thongBao.isNotEmpty) ...[
            const SizedBox(height: 10),
            LiquidGlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(12),
              child: Text(data.thongBao, style: const TextStyle(fontSize: 13)),
            ),
          ],
          const SizedBox(height: 12),
          if (filteredEntries.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text('Không có lịch học phù hợp trong học kỳ này.'),
              ),
            )
          else if (_groupByCourse)
            for (final group in filteredGroups) ...[
              _CourseGroupCard(group: group),
              const SizedBox(height: 12),
            ]
          else
            ..._buildByDayWidgets(context, filteredEntries),
        ],
      ),
    );
  }

  List<Widget> _buildByDayWidgets(
    BuildContext context,
    List<SemesterScheduleEntry> entries,
  ) {
    final sorted = List<SemesterScheduleEntry>.from(entries)
      ..sort((a, b) {
        final d = a.daySortOrder.compareTo(b.daySortOrder);
        if (d != 0) return d;
        final t = a.tbd.compareTo(b.tbd);
        if (t != 0) return t;
        return a.tenMon.compareTo(b.tenMon);
      });

    final grouped = <int, List<SemesterScheduleEntry>>{};
    for (final e in sorted) {
      grouped.putIfAbsent(e.daySortOrder, () => []).add(e);
    }

    final widgets = <Widget>[];
    for (final bucket in grouped.values) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text(
            bucket.first.dayLabel,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      );
      for (final e in bucket) {
        widgets.add(_FlatEntryCard(entry: e));
        widgets.add(const SizedBox(height: 10));
      }
    }
    return widgets;
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _StatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseGroupCard extends StatelessWidget {
  final SemesterScheduleGroup group;

  const _CourseGroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (group.maMon.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    group.maMon,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
              if (group.nhomTo.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  'Nhóm ${group.nhomTo}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              if (group.soTc.isNotEmpty)
                Text(
                  '${group.soTc} TC',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            group.tenMon,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          if (group.tenLop.isNotEmpty ||
              group.soTietLt > 0 ||
              group.soTietTh > 0) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (group.tenLop.isNotEmpty) 'Lớp: ${group.tenLop}',
                if (group.soTietLt > 0) 'LT: ${group.soTietLt} tiết',
                if (group.soTietTh > 0) 'TH: ${group.soTietTh} tiết',
              ].join(' • '),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 10),
          for (int i = 0; i < group.entries.length; i++) ...[
            if (i > 0) const Divider(height: 14),
            _SessionLine(entry: group.entries[i]),
          ],
        ],
      ),
    );
  }
}

class _SessionLine extends StatelessWidget {
  final SemesterScheduleEntry entry;

  const _SessionLine({required this.entry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              [
                entry.dayLabel,
                if (entry.periodLabel.isNotEmpty) entry.periodLabel,
                if (entry.timeLabel.isNotEmpty) '(${entry.timeLabel})',
              ].join(' • '),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            if (entry.isDayBu)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Dạy bù',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            if (entry.roomDisplay.isNotEmpty)
              _IconMeta(icon: Icons.room_outlined, text: entry.roomDisplay),
            if (entry.gv.isNotEmpty)
              _IconMeta(icon: Icons.person_outline, text: entry.gv),
            if (entry.tooltip.isNotEmpty)
              _IconMeta(icon: Icons.date_range_outlined, text: entry.tooltip),
          ],
        ),
        if (entry.tkb.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Tuần: ${entry.tkb}',
            style: TextStyle(
              fontSize: 11.5,
              fontFamily: 'monospace',
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _FlatEntryCard extends StatelessWidget {
  final SemesterScheduleEntry entry;

  const _FlatEntryCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LiquidGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.tenMon,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              if (entry.maMon.isNotEmpty)
                Text(
                  entry.maMon,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _SessionLine(entry: entry),
        ],
      ),
    );
  }
}

class _IconMeta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IconMeta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: color),
          ),
        ),
      ],
    );
  }
}
