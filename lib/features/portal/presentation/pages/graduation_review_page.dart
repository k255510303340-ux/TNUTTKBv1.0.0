// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase1_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class GraduationReviewPage extends ConsumerWidget {
  const GraduationReviewPage({super.key});

  static const _accent = Color(0xFF9333EA);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final school = ref.watch(activeSchoolProvider);
    final asyncReview = ref.watch(graduationReviewProvider);
    final scheme = Theme.of(context).colorScheme;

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
                          'Kết quả xét tốt nghiệp',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tải lại',
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () =>
                            ref.invalidate(graduationReviewProvider),
                      ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'Xét tốt nghiệp (Web)',
                          targetRoute: '/#/xemkqtotnghiep',
                          accentColor: _accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: asyncReview.when(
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
                              'Không tải được kết quả xét tốt nghiệp:\n$err',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            LiquidGlassButton(
                              label: 'Thử lại',
                              icon: Icons.refresh_rounded,
                              color: _accent,
                              onPressed: () =>
                                  ref.invalidate(graduationReviewProvider),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (review) => RefreshIndicator(
                    onRefresh: () async {
                      final _ =
                          await ref.refresh(graduationReviewProvider.future);
                    },
                    child: _buildBody(context, ref, review),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    GraduationReviewResponse review,
  ) {
    final school = ref.watch(activeSchoolProvider);
    final scheme = Theme.of(context).colorScheme;
    final statusColor =
        review.isPassed ? const Color(0xFF16A34A) : const Color(0xFFD97706);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  review.isPassed
                      ? Icons.workspace_premium_rounded
                      : Icons.hourglass_top_rounded,
                  size: 30,
                  color: statusColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                review.isPassed
                    ? 'Đạt điều kiện tốt nghiệp'
                    : 'Chưa đạt / Chưa có kết quả',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: statusColor,
                ),
              ),
              if (review.message.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  review.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (review.summaryRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          const _SectionTitle(title: 'Thông tin xét duyệt'),
          LiquidGlassCard(
            borderRadius: 18,
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (int i = 0; i < review.summaryRows.length; i++) ...[
                  if (i > 0) const Divider(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          review.summaryRows[i].label,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: Text(
                          review.summaryRows[i].value,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _SectionTitle(
          title: 'Hồ sơ / Chứng chỉ đã nộp (${review.submittedDocs.length})',
        ),
        if (review.submittedDocs.isEmpty)
          LiquidGlassCard(
            borderRadius: 18,
            padding: const EdgeInsets.all(14),
            child: Text(
              'Chưa ghi nhận hồ sơ tốt nghiệp nào đã nộp trên hệ thống.',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          )
        else
          for (final doc in review.submittedDocs) ...[
            _RecordCard(record: doc),
            const SizedBox(height: 8),
          ],
        if (review.detailRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _SectionTitle(
              title: 'Chi tiết tiêu chí (${review.detailRows.length})'),
          for (final row in review.detailRows) ...[
            _RecordCard(record: row),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 18),
        LiquidGlassButton(
          label: 'Đối chiếu trực tiếp trên cổng Web',
          icon: Icons.open_in_new_rounded,
          color: _accent,
          onPressed: () => PortalQuickLauncher.openPortalRoute(
            context: context,
            ref: ref,
            school: school,
            title: 'Xét tốt nghiệp (Web)',
            targetRoute: '/#/xemkqtotnghiep',
            accentColor: _accent,
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  final GraduationRecord record;

  const _RecordCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fields = record.fields;
    return LiquidGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          for (int i = 0; i < fields.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    fields[i].label,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Text(
                    fields[i].value,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
