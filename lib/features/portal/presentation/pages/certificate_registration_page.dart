// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase3_models.dart';
import 'package:tnut_student_app/features/portal/electronic_invoice_file_helper.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/utils/portal_pdf_opener.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class CertificateRegistrationPage extends ConsumerStatefulWidget {
  final int initialTab; // 0 = Đã đăng ký, 1 = Đăng ký mới
  final int initialLoaiGcn; // 0 = Giấy chứng nhận, 1 = Bảng điểm SV

  const CertificateRegistrationPage({
    super.key,
    this.initialTab = 0,
    this.initialLoaiGcn = 0,
  });

  @override
  ConsumerState<CertificateRegistrationPage> createState() =>
      _CertificateRegistrationPageState();
}

class _CertificateRegistrationPageState
    extends ConsumerState<CertificateRegistrationPage> {
  static const _accent = Color(0xFF0EA5E9);

  late int _tab;
  late int _loaiGcn;
  bool _allSemesters = false;
  CertificateCategory? _selectedCategory;
  final _reasonCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  bool _busy = false;
  String? _printingId;

  ({int loaiGcn, bool allSemesters}) get _queryKey =>
      (loaiGcn: _loaiGcn, allSemesters: _allSemesters);

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _loaiGcn = widget.initialLoaiGcn;
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  String _cleanError(Object e) {
    final s = e.toString().trim();
    if (s.startsWith('Exception: ')) return s.substring(11);
    return s;
  }

  String _formatVnd(double amount) {
    final digits = amount.round().abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final posFromEnd = digits.length - i;
      buf.write(digits[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) buf.write('.');
    }
    return '${buf.toString()} đ';
  }

  Color _statusColor(int code) {
    return switch (code) {
      0 => const Color(0xFFD97706),
      1 => const Color(0xFF0284C7),
      2 => const Color(0xFF16A34A),
      3 => const Color(0xFFDC2626),
      _ => const Color(0xFF64748B),
    };
  }

  void _openWebFallback(UniversityProfile school) {
    PortalQuickLauncher.openPortalRoute(
      context: context,
      ref: ref,
      school: school,
      title: _loaiGcn == 1 ? 'Đăng ký bảng điểm' : 'Đăng ký Giấy chứng nhận',
      targetRoute: _loaiGcn == 1 ? '/#/dkbangdiemsv' : '/#/dkgiaychungnhan',
      accentColor: _accent,
    );
  }

  Future<void> _pickCategory(List<CertificateCategory> categories) async {
    final searchCtrl = TextEditingController();
    String query = '';

    final picked = await showModalBottomSheet<CertificateCategory>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.trim().toLowerCase();
          final matches = q.isEmpty
              ? categories
              : categories
                  .where(
                    (c) =>
                        c.name.toLowerCase().contains(q) ||
                        c.code.toLowerCase().contains(q) ||
                        c.groupName.toLowerCase().contains(q),
                  )
                  .toList();

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.78,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Tìm loại giấy chứng nhận...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                ),
                Expanded(
                  child: matches.isEmpty
                      ? const Center(
                          child: Text('Không tìm thấy loại giấy phù hợp.'),
                        )
                      : ListView.separated(
                          itemCount: matches.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final c = matches[i];
                            final subParts = <String>[
                              if (c.code.isNotEmpty) c.code,
                              if (c.groupName.isNotEmpty) c.groupName,
                              if (c.fee > 0) 'Lệ phí: ${_formatVnd(c.fee)}',
                            ];
                            return ListTile(
                              title: Text(
                                c.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: subParts.isNotEmpty
                                  ? Text(subParts.join(' • '))
                                  : null,
                              onTap: () => Navigator.of(ctx).pop(c),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );

    searchCtrl.dispose();
    if (picked != null && mounted) {
      setState(() => _selectedCategory = picked);
    }
  }

  Future<void> _submit(
    UniversityProfile school,
    CertificateBundle bundle,
  ) async {
    final category = _selectedCategory;
    if (category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn loại giấy cần đăng ký.')),
      );
      return;
    }
    if (bundle.requireReason && _reasonCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập lý do / nội dung đề nghị.')),
      );
      return;
    }

    if (category.requiresAttachment ||
        (category.requiresFee && bundle.hasOnlineFee)) {
      final goWeb = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cần thao tác bổ sung trên Web'),
          content: Text(
            category.requiresAttachment
                ? 'Loại giấy "${category.name}" yêu cầu đính kèm tệp minh chứng.'
                : 'Loại giấy "${category.name}" có thu lệ phí (${_formatVnd(category.fee)}) qua cổng thanh toán.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Mở trên Web'),
            ),
          ],
        ),
      );
      if (goWeb == true && mounted) {
        _openWebFallback(school);
      }
      return;
    }

    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;
    setState(() => _busy = true);
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final msg = await ref
          .read(nativePhase3RepositoryProvider)
          .submitCertificateRequest(
            school,
            loaiGcn: _loaiGcn,
            category: category,
            reason: _reasonCtrl.text,
            quantity: qty > 0 ? qty : 1,
            isDemo: isDemo,
          );
      if (!mounted) return;
      setState(() {
        _selectedCategory = null;
        _reasonCtrl.clear();
        _qtyCtrl.text = '1';
        _tab = 0;
      });
      ref.invalidate(certificateBundleProvider(_queryKey));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(
    UniversityProfile school,
    CertificateRequestItem item,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa yêu cầu giấy chứng nhận'),
        content: Text('Xác nhận xóa yêu cầu "${item.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final msg = await ref
          .read(nativePhase3RepositoryProvider)
          .deleteCertificateRequest(
            school,
            idGiayCnSv: item.id,
            isDemo: isDemo,
          );
      if (!mounted) return;
      ref.invalidate(certificateBundleProvider(_queryKey));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printCertificate(
    UniversityProfile school,
    CertificateRequestItem item,
  ) async {
    setState(() => _printingId = item.id);
    try {
      if (item.fileUrl.isNotEmpty &&
          (item.fileUrl.startsWith('http://') ||
              item.fileUrl.startsWith('https://'))) {
        await ElectronicInvoiceFileHelper.openUrl(item.fileUrl);
        return;
      }
      final isDemo = ref.read(isDemoSessionProvider);
      final pdf = await ref
          .read(nativePhase3RepositoryProvider)
          .fetchCertificatePdf(
            school,
            idGiayCnSv: item.id,
            isDemo: isDemo,
          );
      if (pdf.url != null && pdf.url!.isNotEmpty) {
        await ElectronicInvoiceFileHelper.openUrl(pdf.url!);
      } else if (pdf.bytes != null && pdf.bytes!.isNotEmpty) {
        await openPortalPdfBytes(pdf.bytes!, 'GCN_${item.id}.pdf');
      } else {
        throw Exception('Không tìm thấy tệp PDF.');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _printingId = null);
    }
  }

  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color color = _accent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.18)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.65)
                : scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? color : scheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundle = ref.watch(certificateBundleProvider(_queryKey));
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
                      const Expanded(
                        child: Text(
                          'Giấy chứng nhận',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Làm mới',
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () =>
                            ref.invalidate(certificateBundleProvider(_queryKey)),
                      ),
                      IconButton(
                        tooltip: 'Mở trên Web',
                        icon: const Icon(Icons.open_in_new_rounded),
                        onPressed: () => _openWebFallback(school),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: LiquidGlassCard(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _pill(
                              label: 'Đã đăng ký',
                              selected: _tab == 0,
                              onTap: () => setState(() => _tab = 0),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _pill(
                              label: 'Đăng ký mới',
                              selected: _tab == 1,
                              onTap: () => setState(() => _tab = 1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _pill(
                            label: 'Giấy chứng nhận',
                            selected: _loaiGcn == 0,
                            onTap: () => setState(() {
                              _loaiGcn = 0;
                              _selectedCategory = null;
                            }),
                          ),
                          const SizedBox(width: 6),
                          _pill(
                            label: 'Bảng điểm SV',
                            selected: _loaiGcn == 1,
                            onTap: () => setState(() {
                              _loaiGcn = 1;
                              _selectedCategory = null;
                            }),
                          ),
                          const Spacer(),
                          if (_tab == 0)
                            _pill(
                              label: _allSemesters ? 'Tất cả HK' : 'HK hiện tại',
                              selected: _allSemesters,
                              onTap: () => setState(
                                () => _allSemesters = !_allSemesters,
                              ),
                            ),
                        ],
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
                      padding: const EdgeInsets.all(20),
                      child: LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _cleanError(err),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: scheme.error),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedButton(
                                  onPressed: () => ref.invalidate(
                                    certificateBundleProvider(_queryKey),
                                  ),
                                  child: const Text('Thử lại'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.icon(
                                  onPressed: () => _openWebFallback(school),
                                  icon: const Icon(Icons.open_in_new_rounded),
                                  label: const Text('Mở Web'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (bundle) => RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(certificateBundleProvider(_queryKey));
                      await ref.read(
                        certificateBundleProvider(_queryKey).future,
                      );
                    },
                    child: _tab == 0
                        ? _buildRegisteredTab(context, school, bundle)
                        : _buildCreateTab(context, school, bundle),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegisteredTab(
    BuildContext context,
    UniversityProfile school,
    CertificateBundle bundle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final items = bundle.requests;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (bundle.semesterLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              '${bundle.semesterLabel} • ${items.length} yêu cầu',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        if (items.isEmpty)
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 36,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  _allSemesters
                      ? 'Chưa có yêu cầu giấy chứng nhận nào.'
                      : 'Chưa có yêu cầu nào trong học kỳ hiện tại.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                if (!_allSemesters) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => setState(() => _allSemesters = true),
                    child: const Text('Xem tất cả học kỳ'),
                  ),
                ],
              ],
            ),
          )
        else
          for (final item in items)
            Padding(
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
                            item.name.isNotEmpty ? item.name : 'Giấy chứng nhận',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _badge(
                          item.displayStatus,
                          _statusColor(item.statusCode),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (item.registeredAt.isNotEmpty)
                          _badge('Ngày ĐK: ${item.registeredAt}', _accent),
                        if (item.certificateNumber.isNotEmpty)
                          _badge(
                            'Số: ${item.certificateNumber}',
                            const Color(0xFF7C3AED),
                          ),
                        if (item.issuedAt.isNotEmpty)
                          _badge(
                            'Ngày cấp: ${item.issuedAt}',
                            const Color(0xFF16A34A),
                          ),
                        if (item.feeAmount > 0)
                          _badge(
                            _formatVnd(item.feeAmount),
                            const Color(0xFFD97706),
                          ),
                      ],
                    ),
                    if (item.reason.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Lý do: ${item.reason}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (item.processingUnit.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Đơn vị xử lý: ${item.processingUnit}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (item.receivePlace.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Nơi nhận: ${item.receivePlace}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (item.note.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Ghi chú: ${item.note}',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (item.canDelete ||
                        item.canPrintOnWeb ||
                        bundle.showPrintButton ||
                        item.fileUrl.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (item.canPrintOnWeb ||
                              bundle.showPrintButton ||
                              item.fileUrl.isNotEmpty)
                            FilledButton.tonalIcon(
                              onPressed: _printingId == item.id
                                  ? null
                                  : () => _printCertificate(school, item),
                              icon: _printingId == item.id
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.picture_as_pdf_rounded,
                                      size: 18,
                                    ),
                              label: const Text('Xem / In PDF'),
                            ),
                          if (item.canDelete) ...[
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => _confirmDelete(school, item),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Xóa'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildCreateTab(
    BuildContext context,
    UniversityProfile school,
    CertificateBundle bundle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selectedCategory;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (bundle.isBlocked)
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chưa thể đăng ký lúc này',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.error,
                  ),
                ),
                const SizedBox(height: 6),
                Text(bundle.blockedMessage),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => _openWebFallback(school),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Kiểm tra trên Web'),
                ),
              ],
            ),
          )
        else
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _loaiGcn == 1
                      ? 'Chọn loại bảng điểm'
                      : 'Chọn loại giấy chứng nhận',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: bundle.categories.isEmpty
                      ? null
                      : () => _pickCategory(bundle.categories),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
                    ),
                    child: Text(
                      selected?.name ??
                          (bundle.categories.isEmpty
                              ? 'Không có danh mục khả dụng'
                              : 'Chạm để chọn (${bundle.categories.length} loại)...'),
                      style: TextStyle(
                        color: selected == null
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (selected != null) ...[
                  if (selected.receivePlace.isNotEmpty ||
                      selected.note.isNotEmpty ||
                      selected.fee > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (selected.fee > 0)
                            Text(
                              'Lệ phí: ${_formatVnd(selected.fee)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          if (selected.receivePlace.isNotEmpty)
                            Text(
                              'Nơi nhận: ${selected.receivePlace}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          if (selected.note.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              selected.note,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
                if (_loaiGcn == 1) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Số lượng bản',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _reasonCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: bundle.requireReason
                        ? 'Lý do / Nội dung đề nghị *'
                        : 'Lý do / Ghi chú (không bắt buộc)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy || bundle.categories.isEmpty
                        ? null
                        : () => _submit(school, bundle),
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                    label: Text(_busy ? 'Đang gửi...' : 'Gửi yêu cầu đăng ký'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}