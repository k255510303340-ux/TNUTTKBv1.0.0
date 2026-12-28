// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';

class GradeTab extends ConsumerStatefulWidget {
  const GradeTab({super.key});

  @override
  ConsumerState<GradeTab> createState() => _GradeTabState();
}

class _GradeTabState extends ConsumerState<GradeTab> {
  String? _selectedSemesterCode; // null = Tất cả các kỳ

  Color _gradeColor(String letter, double score10, Color fallback) {
    switch (letter.trim().toUpperCase()) {
      case 'A+':
      case 'A':
        return const Color(0xFF16A34A);
      case 'B+':
      case 'B':
        return const Color(0xFF2563EB);
      case 'C+':
      case 'C':
        return const Color(0xFFD97706);
      case 'D+':
      case 'D':
        return const Color(0xFFEA580C);
      case 'F':
        return const Color(0xFFDC2626);
      default:
        if (score10 >= 8.5) return const Color(0xFF16A34A);
        if (score10 >= 7.0) return const Color(0xFF2563EB);
        if (score10 >= 5.5) return const Color(0xFFD97706);
        if (score10 >= 4.0) return const Color(0xFFEA580C);
        return fallback;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncOverview = ref.watch(gradeOverviewProvider);
    final school = ref.watch(activeSchoolProvider);
    final scheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(gradeOverviewProvider);
        await ref.read(gradeOverviewProvider.future);
      },
      child: asyncOverview.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 50),
            LiquidGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 46,
                    color: scheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text('Lỗi tải bảng điểm: $err', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  LiquidGlassButton(
                    label: 'Thử lại',
                    icon: Icons.refresh_rounded,
                    color: school.accentColor,
                    onPressed: () => ref.invalidate(gradeOverviewProvider),
                  ),
                ],
              ),
            ),
          ],
        ),
        data: (overview) {
          if (overview.semesters.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: const [
                SizedBox(height: 80),
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Chưa có dữ liệu điểm.')),
                ),
              ],
            );
          }

          final validSelection = overview.semesters.any(
            (s) => s.semesterCode == _selectedSemesterCode,
          );
          final activeCode = validSelection ? _selectedSemesterCode : null;

          final visibleSemesters = activeCode == null
              ? overview.semesters
              : overview.semesters
                  .where((s) => s.semesterCode == activeCode)
                  .toList();

          final gpaProgress = (overview.cumulativeGpa4 / 4.0).clamp(0.0, 1.0);

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // 1. Thẻ GPA tích lũy toàn khóa
              LiquidGlassCard(
                borderRadius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: school.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            color: school.accentColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'GPA tích lũy toàn khóa',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                overview.isFromServer
                                    ? 'Số liệu chính thức từ ${school.shortName}'
                                    : 'Tự tính theo trọng số tín chỉ',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: school.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            overview.displayRank,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: school.accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _MetricTile(
                            label: 'GPA (Hệ 4)',
                            value: overview.cumulativeGpa4.toStringAsFixed(2),
                            accent: school.accentColor,
                          ),
                        ),
                        Expanded(
                          child: _MetricTile(
                            label: 'TB (Hệ 10)',
                            value: overview.cumulativeGpa10.toStringAsFixed(2),
                          ),
                        ),
                        Expanded(
                          child: _MetricTile(
                            label: 'TC tích lũy',
                            value: '${overview.cumulativeCredits}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: gpaProgress,
                        minHeight: 7,
                        color: school.accentColor,
                        backgroundColor:
                            scheme.onSurfaceVariant.withValues(alpha: 0.16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Bộ lọc học kỳ
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _SemesterChip(
                      label: 'Tất cả (${overview.semesters.length} kỳ)',
                      selected: activeCode == null,
                      accentColor: school.accentColor,
                      onTap: () => setState(() => _selectedSemesterCode = null),
                    ),
                    const SizedBox(width: 8),
                    for (final sem in overview.semesters) ...[
                      _SemesterChip(
                        label: sem.semesterName,
                        selected: activeCode == sem.semesterCode,
                        accentColor: school.accentColor,
                        onTap: () => setState(
                          () => _selectedSemesterCode = sem.semesterCode,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 3. Danh sách từng học kỳ kèm GPA học kỳ đó
              for (final sem in visibleSemesters) ...[
                _SemesterSummaryBanner(
                  semester: sem,
                  accentColor: school.accentColor,
                ),
                const SizedBox(height: 10),
                if (sem.courses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: LiquidGlassCard(
                      borderRadius: 18,
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: Text('Học kỳ này chưa có môn học có điểm.'),
                      ),
                    ),
                  )
                else
                  for (final g in sem.courses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _gradeColor(
                                  g.letterGrade,
                                  g.score10,
                                  school.accentColor,
                                ).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                g.letterGrade.isEmpty ? '-' : g.letterGrade,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: _gradeColor(
                                    g.letterGrade,
                                    g.score10,
                                    school.accentColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    g.subjectName,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    [
                                      if (g.subjectCode.isNotEmpty)
                                        g.subjectCode,
                                      '${g.credits} tín chỉ',
                                    ].join(' • '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  g.score10 > 0
                                      ? g.score10.toStringAsFixed(1)
                                      : '-',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  g.score4 > 0
                                      ? 'Hệ 4: ${g.score4.toStringAsFixed(1)}'
                                      : 'Chưa có điểm',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _MetricTile({
    required this.label,
    required this.value,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SemesterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const _SemesterChip({
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color:
              selected ? accentColor : scheme.surface.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? accentColor
                : scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _SemesterSummaryBanner extends StatelessWidget {
  final SemesterGradeSummary semester;
  final Color accentColor;

  const _SemesterSummaryBanner({
    required this.semester,
    required this.accentColor,
  });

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
              Expanded(
                child: Text(
                  semester.semesterName,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  semester.displayRank,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SmallStat(
                  label: 'GPA kỳ (Hệ 4)',
                  value: semester.gpa4 > 0
                      ? semester.gpa4.toStringAsFixed(2)
                      : '--',
                  color: accentColor,
                ),
              ),
              Expanded(
                child: _SmallStat(
                  label: 'TB kỳ (Hệ 10)',
                  value: semester.gpa10 > 0
                      ? semester.gpa10.toStringAsFixed(2)
                      : '--',
                ),
              ),
              Expanded(
                child: _SmallStat(
                  label: 'TC đạt',
                  value: '${semester.creditsPassed}/${semester.totalCredits}',
                ),
              ),
            ],
          ),
          if (semester.cumulativeGpa4 > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Tích lũy đến kỳ này: ${semester.cumulativeGpa4.toStringAsFixed(2)} (hệ 4) • ${semester.cumulativeGpa10.toStringAsFixed(2)} (hệ 10) • ${semester.cumulativeCredits} TC',
              style: TextStyle(
                fontSize: 11.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _SmallStat({
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
