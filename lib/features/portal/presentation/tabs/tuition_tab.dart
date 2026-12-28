// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/extended_feature_page.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/portal_webview_page.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';

class TuitionTab extends ConsumerWidget {
  const TuitionTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(tuitionsProvider);
    final eduBillAsync = ref.watch(eduBillProvider);
    final school = ref.watch(activeSchoolProvider);
    final scheme = Theme.of(context).colorScheme;
    final money =
        NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(eduBillProvider);
        ref.invalidate(tuitionsProvider);
        await ref.read(tuitionsProvider.future);
      },
      child: asyncData.when(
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
                  Text('Lỗi tải học phí: $err', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  LiquidGlassButton(
                    label: 'Thử lại',
                    icon: Icons.refresh_rounded,
                    color: school.accentColor,
                    onPressed: () {
                      ref.invalidate(tuitionsProvider);
                      ref.invalidate(eduBillProvider);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        data: (items) {
          final totalDebt =
              items.fold<double>(0, (s, e) => s + e.remainingAmount);
          final hasDebt = totalDebt > 0;

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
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
                            color: (hasDebt
                                    ? scheme.error
                                    : const Color(0xFF16A34A))
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            hasDebt
                                ? Icons.account_balance_wallet_outlined
                                : Icons.verified_rounded,
                            color: hasDebt
                                ? scheme.error
                                : const Color(0xFF16A34A),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hasDebt
                                    ? 'Tổng công nợ còn lại'
                                    : 'Tình trạng học phí',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hasDebt
                                    ? money.format(totalDebt)
                                    : 'Đã hoàn thành tất cả học kỳ',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: hasDebt
                                          ? scheme.error
                                          : const Color(0xFF16A34A),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _buildEduBillSection(
                context,
                ref,
                school,
                eduBillAsync,
                money,
              ),
              const SizedBox(height: 14),
              if (items.isEmpty)
                const LiquidGlassCard(
                  borderRadius: 22,
                  padding: EdgeInsets.all(22),
                  child: Center(
                    child: Text('Chưa có dữ liệu tổng hợp học phí.'),
                  ),
                )
              else
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: LiquidGlassCard(
                      borderRadius: 22,
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.semester,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (item.isFullyPaid
                                          ? const Color(0xFF16A34A)
                                          : scheme.error)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  item.isFullyPaid ? 'Hoàn thành' : 'Còn nợ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: item.isFullyPaid
                                        ? const Color(0xFF16A34A)
                                        : scheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: item.progress.clamp(0.0, 1.0),
                              minHeight: 7,
                              color: item.isFullyPaid
                                  ? const Color(0xFF16A34A)
                                  : school.accentColor,
                              backgroundColor: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.16),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Phải đóng',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                money.format(item.totalAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Đã đóng',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                money.format(item.paidAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                item.isFullyPaid ? 'Trạng thái' : 'Còn nợ',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                item.isFullyPaid
                                    ? 'Đã hoàn thành'
                                    : money.format(item.remainingAmount),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: item.isFullyPaid
                                      ? const Color(0xFF16A34A)
                                      : scheme.error,
                                ),
                              ),
                            ],
                          ),
                          if (!item.isFullyPaid &&
                              item.deadline.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Hạn nộp: ${item.deadline}',
                              style: TextStyle(
                                color: scheme.error,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEduBillSection(
    BuildContext context,
    WidgetRef ref,
    UniversityProfile school,
    AsyncValue<EduBillSummary?> eduBillAsync,
    NumberFormat money,
  ) {
    final scheme = Theme.of(context).colorScheme;

    return eduBillAsync.when(
      loading: () => LiquidGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              'Đang kiểm tra cổng nộp học phí EduBill...',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      error: (_, __) => LiquidGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.qr_code_2_rounded, color: school.accentColor),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Không kiểm tra được trạng thái EduBill.',
                style: TextStyle(fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(eduBillProvider),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
      data: (summary) {
        if (summary == null) {
          return const SizedBox.shrink();
        }
        final slipCount = summary.slips.length + summary.dormSlips.length;

        return LiquidGlassCard(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    summary.isPaymentOpen
                        ? Icons.qr_code_2_rounded
                        : Icons.schedule_rounded,
                    color: summary.isPaymentOpen
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFD97706),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.isPaymentOpen
                              ? 'Nộp học phí trực tuyến (EduBill)'
                              : 'Cổng nộp học phí EduBill',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          summary.targetSemester.isNotEmpty
                              ? 'Kỳ thu: ${summary.targetSemester} • $slipCount phiếu báo'
                              : '$slipCount phiếu báo hiện có',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ExtendedFeaturePage(
                            school: school,
                            featureId: 'receipts',
                            repository:
                                ref.read(extendedPortalRepositoryProvider),
                          ),
                        ),
                      );
                    },
                    child: const Text('Chi tiết'),
                  ),
                ],
              ),
              if (summary.statusMessage.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  summary.statusMessage,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (summary.slips.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final slip in summary.slips.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            slip.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          money.format(slip.amount),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: school.accentColor,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (summary.canOpenEduBill) ...[
                const SizedBox(height: 12),
                LiquidGlassButton(
                  label: summary.buttonTitle,
                  icon: Icons.payments_rounded,
                  color: school.accentColor,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PortalWebViewPage(
                          title: 'Cổng thanh toán EduBill',
                          initialUrl: summary.eduBillUrl,
                          accentColor: school.accentColor,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
