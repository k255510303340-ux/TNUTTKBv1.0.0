// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase2_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class CourseWithdrawalPage extends ConsumerStatefulWidget {
  const CourseWithdrawalPage({super.key});

  @override
  ConsumerState<CourseWithdrawalPage> createState() =>
      _CourseWithdrawalPageState();
}

class _CourseWithdrawalPageState extends ConsumerState<CourseWithdrawalPage> {
  static const _accent = Color(0xFFDC2626);
  bool _busy = false;

  String _fmtCredits(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  Future<void> _handleWithdraw(
    WithdrawalBundle bundle,
    WithdrawableCourseItem item,
  ) async {
    if (bundle.isPeriodClosed) return;
    final remaining = bundle.totalActiveCredits - item.soTinChi;
    final belowMin = bundle.minCredits > 0 && remaining < bundle.minCredits;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận rút môn học'),
        content: Text(
          'Bạn có chắc muốn rút môn "${item.tenMon}" (${_fmtCredits(item.soTinChi)} TC)?'
          '${belowMin ? '\n\nLưu ý: Sau khi rút còn ${_fmtCredits(remaining)} TC (thấp hơn mức tối thiểu ${_fmtCredits(bundle.minCredits)} TC).' : ''}'
          '${bundle.requireEmailOtp ? '\n\nHệ thống sẽ gửi mã xác nhận về email sinh viên của bạn.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(bundle.requireEmailOtp ? 'Gửi mã email' : 'Rút môn'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final school = ref.read(activeSchoolProvider);
    final isDemo = ref.read(isDemoSessionProvider);
    final repo = ref.read(nativePhase2RepositoryProvider);

    setState(() => _busy = true);
    try {
      if (bundle.requireEmailOtp) {
        final msg = await repo.sendWithdrawEmailOtp(
          school,
          idKqdk: item.idKqdk,
          isDemo: isDemo,
        );
        if (!mounted) return;
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
        await _showOtpDialog(item);
      } else {
        final msg = await repo.withdrawCourseDirect(
          school,
          idKqdk: item.idKqdk,
          idMon: item.idMon,
          isDemo: isDemo,
        );
        if (!mounted) return;
        ref.invalidate(withdrawalBundleProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showOtpDialog(WithdrawableCourseItem item) async {
    final otpCtrl = TextEditingController();
    bool verifying = false;
    String? errText;

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nhập mã xác nhận từ email'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nhập chuỗi mã xác nhận rút môn "${item.tenMon}" vừa được gửi tới email sinh viên.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: otpCtrl,
                enabled: !verifying,
                decoration: const InputDecoration(
                  labelText: 'Mã xác nhận',
                  border: OutlineInputBorder(),
                ),
              ),
              if (errText != null) ...[
                const SizedBox(height: 8),
                Text(
                  errText!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: verifying ? null : () => Navigator.pop(ctx, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _accent),
              onPressed: verifying
                  ? null
                  : () async {
                      if (otpCtrl.text.trim().isEmpty) {
                        setDialogState(
                          () => errText = 'Vui lòng nhập mã xác nhận.',
                        );
                        return;
                      }
                      setDialogState(() {
                        verifying = true;
                        errText = null;
                      });
                      try {
                        final school = ref.read(activeSchoolProvider);
                        final isDemo = ref.read(isDemoSessionProvider);
                        await ref
                            .read(nativePhase2RepositoryProvider)
                            .confirmWithdrawWithEmailOtp(
                              school,
                              idKqdk: item.idKqdk,
                              otpCode: otpCtrl.text,
                              isDemo: isDemo,
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setDialogState(() {
                          verifying = false;
                          errText = e.toString();
                        });
                      }
                    },
              child: Text(verifying ? 'Đang xác nhận...' : 'Xác nhận rút'),
            ),
          ],
        ),
      ),
    );

    otpCtrl.dispose();
    if (ok == true && mounted) {
      ref.invalidate(withdrawalBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã rút môn học thành công.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundle = ref.watch(withdrawalBundleProvider);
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
                          'Rút môn học đã đăng ký',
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
                            ref.invalidate(withdrawalBundleProvider),
                      ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'Rút môn học đã đăng ký',
                          targetRoute: '/#/rutmonhoc',
                          accentColor: _accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: asyncBundle.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: scheme.error,
                              size: 40,
                            ),
                            const SizedBox(height: 10),
                            Text(err.toString(), textAlign: TextAlign.center),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () =>
                                  ref.invalidate(withdrawalBundleProvider),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (bundle) {
                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(withdrawalBundleProvider);
                        await ref.read(withdrawalBundleProvider.future);
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        children: [
                          LiquidGlassCard(
                            borderRadius: 18,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _MetricTile(
                                    label: 'Đang ĐK',
                                    value: '${bundle.activeItems.length} môn',
                                  ),
                                ),
                                Expanded(
                                  child: _MetricTile(
                                    label: 'Tổng TC',
                                    value: _fmtCredits(
                                      bundle.totalActiveCredits,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _MetricTile(
                                    label: 'TC tối thiểu',
                                    value: bundle.minCredits > 0
                                        ? _fmtCredits(bundle.minCredits)
                                        : '—',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (bundle.requireEmailOtp) ...[
                            const SizedBox(height: 10),
                            LiquidGlassCard(
                              borderRadius: 14,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.mark_email_read_outlined,
                                    size: 18,
                                    color: _accent,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Nhà trường bật xác nhận rút môn qua email sinh viên.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          if (bundle.items.isEmpty)
                            LiquidGlassCard(
                              borderRadius: 20,
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 42,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    bundle.serverMessage.isNotEmpty
                                        ? bundle.serverMessage
                                        : 'Không tìm thấy môn học nào trong danh sách rút môn.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (final item in bundle.items) ...[
                              LiquidGlassCard(
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.tenMon.isNotEmpty
                                                    ? item.tenMon
                                                    : item.maMon,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                [
                                                  item.maMon,
                                                  if (item.nhomTo.isNotEmpty)
                                                    'Nhóm ${item.nhomTo}',
                                                  '${_fmtCredits(item.soTinChi)} TC',
                                                ].join(' • '),
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: (item.isWithdrawn
                                                    ? scheme.onSurfaceVariant
                                                    : const Color(0xFF16A34A))
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            item.isWithdrawn
                                                ? 'Đã rút'
                                                : (item.trangThai.isNotEmpty
                                                    ? item.trangThai
                                                    : 'Đang ĐK'),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: item.isWithdrawn
                                                  ? scheme.onSurfaceVariant
                                                  : const Color(0xFF16A34A),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.lop.isNotEmpty ||
                                        item.ngayDangKy.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        [
                                          if (item.lop.isNotEmpty)
                                            'Lớp: ${item.lop}',
                                          if (item.ngayDangKy.isNotEmpty)
                                            'ĐK: ${NativePhase2Parsers.formatDateText(item.ngayDangKy)}',
                                        ].join(' • '),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                    if (!item.isWithdrawn &&
                                        item.enableDelete) ...[
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: _accent,
                                            side: const BorderSide(
                                              color: _accent,
                                            ),
                                          ),
                                          onPressed: _busy
                                              ? null
                                              : () => _handleWithdraw(
                                                    bundle,
                                                    item,
                                                  ),
                                          icon: const Icon(
                                            Icons.remove_circle_outline_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Rút môn'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
