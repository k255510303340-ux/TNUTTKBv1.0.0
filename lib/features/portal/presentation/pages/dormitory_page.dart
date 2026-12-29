// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase3_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class DormitoryPage extends ConsumerStatefulWidget {
  final int initialTab; // 0 = Đơn & Phòng KTX, 1 = Đăng ký KTX

  const DormitoryPage({super.key, this.initialTab = 0});

  @override
  ConsumerState<DormitoryPage> createState() => _DormitoryPageState();
}

class _DormitoryPageState extends ConsumerState<DormitoryPage> {
  static const _accent = Color(0xFF059669);

  late int _tab;
  final _cmndCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _birthPlaceCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _priorityReasonCtrl = TextEditingController();

  bool _prefilledProfile = false;
  bool _prefilledDates = false;
  int _genderCode = 0; // 0 = Nam, 1 = Nữ (chuẩn TNUT)
  DateTime? _fromDate;
  DateTime? _toDate;
  bool _isWholeRoom = false;

  DormLookupOption? _residentType;
  DormLookupOption? _priorityType;
  DormLookupOption? _roomQuality;

  List<DormRoomOption> _rooms = const [];
  bool _searchedRooms = false;
  bool _searchingRooms = false;
  bool _busy = false;
  int? _extensionChoice;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
    _loadStudentProfilePrefill();
  }

  @override
  void dispose() {
    _cmndCtrl.dispose();
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _birthPlaceCtrl.dispose();
    _addressCtrl.dispose();
    _priorityReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStudentProfilePrefill() async {
    if (_prefilledProfile) return;
    _prefilledProfile = true;
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      if (isDemo) {
        if (!mounted) return;
        setState(() {
          _cmndCtrl.text = '019203001234';
          _nameCtrl.text = 'Nguyễn Văn A';
          _dobCtrl.text = '15/08/2004';
          _phoneCtrl.text = '0987654321';
          _emailCtrl.text = 'sinhvien@tnut.edu.vn';
          _birthPlaceCtrl.text = 'Thái Nguyên';
          _addressCtrl.text = 'Tích Lương, TP Thái Nguyên';
          _genderCode = 0;
        });
        return;
      }
      final school = ref.read(activeSchoolProvider);
      final StudentProfileInfo info = await ref
          .read(extendedPortalRepositoryProvider)
          .fetchStudentProfile(school);
      if (!mounted || info.isEmpty) return;
      setState(() {
        if (_cmndCtrl.text.isEmpty) _cmndCtrl.text = info.idCard;
        if (_nameCtrl.text.isEmpty) _nameCtrl.text = info.fullName;
        if (_dobCtrl.text.isEmpty) _dobCtrl.text = info.dateOfBirth;
        if (_phoneCtrl.text.isEmpty) _phoneCtrl.text = info.phone;
        if (_emailCtrl.text.isEmpty) {
          _emailCtrl.text =
              info.email.isNotEmpty ? info.email : info.personalEmail;
        }
        if (_birthPlaceCtrl.text.isEmpty) _birthPlaceCtrl.text = info.placeOfBirth;
        if (_addressCtrl.text.isEmpty) _addressCtrl.text = info.address;
        if (info.gender.toLowerCase().contains('nữ')) {
          _genderCode = 1;
        } else if (info.gender.toLowerCase().contains('nam')) {
          _genderCode = 0;
        }
      });
    } catch (_) {
      // Bỏ qua nếu không tải được hồ sơ tự điền; người dùng vẫn nhập tay được.
    }
  }

  String _cleanError(Object e) {
    final s = e.toString().trim();
    if (s.startsWith('Exception: ')) return s.substring(11);
    return s;
  }

  String _formatDmy(DateTime? dt) {
    if (dt == null) return '';
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${p2(dt.day)}/${p2(dt.month)}/${dt.year}';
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

  void _openWebFallback(UniversityProfile school, {bool register = false}) {
    PortalQuickLauncher.openPortalRoute(
      context: context,
      ref: ref,
      school: school,
      title: register ? 'Đăng ký Ký túc xá' : 'Phòng Ký túc xá',
      targetRoute: register ? '/#/dkkytucxa' : '/#/xemktxdadangky',
      accentColor: _accent,
    );
  }

  void _syncDefaults(DormBundle bundle) {
    if (_residentType == null && bundle.residentTypes.isNotEmpty) {
      _residentType = bundle.residentTypes.first;
    }

    final serverStart = parseDormFlexibleDate(bundle.fixedStartDate);
    final serverEnd = parseDormFlexibleDate(bundle.fixedEndDate);

    if (bundle.isFixedDateRange && (serverStart != null || serverEnd != null)) {
      if (serverStart != null) _fromDate = serverStart;
      if (serverEnd != null) _toDate = serverEnd;
      _prefilledDates = true;
    } else if (!_prefilledDates) {
      if (serverStart != null || serverEnd != null) {
        if (serverStart != null) _fromDate = serverStart;
        if (serverEnd != null) _toDate = serverEnd;
        _prefilledDates = true;
      } else {
        final now = DateTime.now();
        _fromDate ??= DateTime(now.year, now.month, now.day);
        _toDate ??= DateTime(now.year + 1, now.month, now.day);
      }
    }

    if (_extensionChoice == null && bundle.extensionInfo != null) {
      _extensionChoice = bundle.extensionInfo!.statusCode;
    }
  }

  Future<void> _pickOption({
    required String title,
    required List<DormLookupOption> options,
    required ValueChanged<DormLookupOption?> onSelected,
    bool allowClear = false,
  }) async {
    final picked =
        await showModalBottomSheet<({bool cleared, DormLookupOption? value})>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (allowClear)
                    ListTile(
                      leading: const Icon(Icons.clear_rounded),
                      title: const Text('Không chọn / Tất cả'),
                      onTap: () =>
                          Navigator.pop(ctx, (cleared: true, value: null)),
                    ),
                  for (final o in options)
                    ListTile(
                      title: Text(o.name),
                      onTap: () =>
                          Navigator.pop(ctx, (cleared: false, value: o)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      onSelected(picked.cleared ? null : picked.value);
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = (isStart ? _fromDate : _toDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2032),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _fromDate = picked;
      } else {
        _toDate = picked;
      }
    });
  }

  Future<void> _searchRooms(
    UniversityProfile school,
    DormBundle bundle,
  ) async {
    if (_fromDate == null || _toDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ngày bắt đầu và kết thúc.')),
      );
      return;
    }
    if (_fromDate!.isAfter(_toDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ngày bắt đầu không được lớn hơn ngày kết thúc.'),
        ),
      );
      return;
    }

    setState(() {
      _searchingRooms = true;
      _searchedRooms = true;
    });
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final rooms = await ref.read(nativePhase3RepositoryProvider).searchDormRooms(
            school,
            fromDateDmy: _formatDmy(_fromDate),
            toDateDmy: _formatDmy(_toDate),
            roomQualityId: _roomQuality?.rawId,
            isWholeRoom: _isWholeRoom,
            pricingMode: bundle.pricingMode ?? (bundle.isFixedDateRange ? 2 : null),
            priorityId: _priorityType?.rawId,
            priorityReason: _priorityReasonCtrl.text,
            residentTypeId: _residentType?.rawId,
            genderValue: _genderCode,
            isDemo: isDemo,
          );
      if (!mounted) return;
      setState(() => _rooms = rooms);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _searchingRooms = false);
    }
  }

  Future<void> _submitRegistration(
    UniversityProfile school,
    DormBundle bundle, {
    DormRoomOption? room,
  }) async {
    if (_cmndCtrl.text.trim().length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập số CCCD/CMND hợp lệ (tối thiểu 9 số).'),
        ),
      );
      return;
    }
    if (_nameCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đầy đủ họ tên và số điện thoại.'),
        ),
      );
      return;
    }
    if (_emailCtrl.text.trim().isEmpty || !_emailCtrl.text.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập email hợp lệ.')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận đăng ký Ký túc xá'),
        content: Text(
          room != null
              ? 'Đăng ký ${room.displayName} (${_formatDmy(_fromDate)} - ${_formatDmy(_toDate)})?'
              : 'Gửi đơn đăng ký lưu trú Ký túc xá?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đăng ký'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _busy = true);
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final msg = await ref
          .read(nativePhase3RepositoryProvider)
          .submitDormRegistration(
            school,
            studentId: bundle.studentId,
            idCard: _cmndCtrl.text,
            fullName: _nameCtrl.text,
            genderValue: _genderCode,
            dateOfBirth: _dobCtrl.text,
            phone: _phoneCtrl.text,
            email: _emailCtrl.text,
            placeOfBirth: _birthPlaceCtrl.text,
            address: _addressCtrl.text,
            residentTypeId: _residentType?.rawId,
            priorityId: _priorityType?.rawId,
            priorityReason: _priorityReasonCtrl.text,
            fromDateDmy: _formatDmy(_fromDate),
            toDateDmy: _formatDmy(_toDate),
            isOpenWithoutDate: bundle.isOpenWithoutDate,
            isWholeRoom: _isWholeRoom,
            selectedRoom: room,
            isDemo: isDemo,
          );
      if (!mounted) return;
      ref.invalidate(dormBundleProvider);
      setState(() => _tab = 0);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteOrder(
    UniversityProfile school,
    DormOrderItem item,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rút đơn đăng ký KTX'),
        content: Text('Xác nhận rút / xóa đơn "${item.displayTitle}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rút đơn'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final msg = await ref.read(nativePhase3RepositoryProvider).deleteDormOrder(
            school,
            orderId: item.id,
            isDemo: isDemo,
          );
      if (!mounted) return;
      ref.invalidate(dormBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveExtension(
    UniversityProfile school,
    DormExtensionInfo ext,
  ) async {
    final choice = _extensionChoice ?? 1;
    setState(() => _busy = true);
    try {
      final isDemo = ref.read(isDemoSessionProvider);
      final msg = await ref
          .read(nativePhase3RepositoryProvider)
          .submitDormExtension(
            school,
            extensionInfo: ext,
            statusCode: choice,
            isDemo: isDemo,
          );
      if (!mounted) return;
      ref.invalidate(dormBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_cleanError(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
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

  Widget _pickerField({
    required String label,
    required String valueText,
    required VoidCallback? onTap,
    IconData icon = Icons.arrow_drop_down_rounded,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          suffixIcon: Icon(icon, size: 20),
        ),
        child: Text(
          valueText.isEmpty ? 'Chạm để chọn...' : valueText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            color: valueText.isEmpty
                ? scheme.onSurfaceVariant
                : scheme.onSurface,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundle = ref.watch(dormBundleProvider);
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
                          'Ký túc xá',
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
                        onPressed: () {
                          setState(() {
                            _prefilledDates = false;
                            _searchedRooms = false;
                            _rooms = const [];
                          });
                          ref.invalidate(dormBundleProvider);
                        },
                      ),
                      IconButton(
                        tooltip: 'Mở trên Web',
                        icon: const Icon(Icons.open_in_new_rounded),
                        onPressed: () =>
                            _openWebFallback(school, register: _tab == 1),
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
                  child: Row(
                    children: [
                      Expanded(
                        child: _pill(
                          label: 'Đơn & Phòng KTX',
                          selected: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _pill(
                          label: 'Đăng ký KTX',
                          selected: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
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
                                  onPressed: () =>
                                      ref.invalidate(dormBundleProvider),
                                  child: const Text('Thử lại'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.icon(
                                  onPressed: () => _openWebFallback(
                                    school,
                                    register: _tab == 1,
                                  ),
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
                  data: (bundle) {
                    _syncDefaults(bundle);
                    return RefreshIndicator(
                      onRefresh: () async {
                        setState(() {
                          _prefilledDates = false;
                          _searchedRooms = false;
                          _rooms = const [];
                        });
                        ref.invalidate(dormBundleProvider);
                        await ref.read(dormBundleProvider.future);
                      },
                      child: _tab == 0
                          ? _buildOrdersTab(context, school, bundle)
                          : _buildRegisterTab(context, school, bundle),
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

  Widget _buildOrdersTab(
    BuildContext context,
    UniversityProfile school,
    DormBundle bundle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final ext = bundle.extensionInfo;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        if (bundle.isCurrentlyStaying)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LiquidGlassCard(
              borderRadius: 20,
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_rounded,
                    color: _accent,
                    size: 22,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tài khoản hiện đang có hợp đồng lưu trú hiệu lực tại Ký túc xá.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (ext != null && ext.isVisible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LiquidGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Gia hạn hợp đồng KTX',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (ext.contractNumber.isNotEmpty)
                        _badge('HĐ: ${ext.contractNumber}', _accent),
                      if (ext.roomCode.isNotEmpty)
                        _badge('Phòng ${ext.roomCode}', const Color(0xFF0284C7)),
                      if (ext.fromDate.isNotEmpty || ext.toDate.isNotEmpty)
                        _badge(
                          '${ext.fromDate} - ${ext.toDate}',
                          const Color(0xFF7C3AED),
                        ),
                    ],
                  ),
                  if (ext.notice.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      ext.notice,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _pill(
                          label: 'Gia hạn tiếp',
                          selected: (_extensionChoice ?? 1) == 1,
                          onTap: () => setState(() => _extensionChoice = 1),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _pill(
                          label: 'Không gia hạn',
                          selected: _extensionChoice == 0,
                          color: const Color(0xFFDC2626),
                          onTap: () => setState(() => _extensionChoice = 0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : () => _saveExtension(school, ext),
                      child: Text(_busy ? 'Đang lưu...' : 'Lưu đăng ký gia hạn'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (bundle.orders.isEmpty)
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(
                  Icons.meeting_room_outlined,
                  size: 36,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  'Chưa có đơn đăng ký hoặc phòng Ký túc xá nào.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                if (!bundle.isCurrentlyStaying) ...[
                  const SizedBox(height: 10),
                  FilledButton.tonal(
                    onPressed: () => setState(() => _tab = 1),
                    child: const Text('Đăng ký phòng KTX ngay'),
                  ),
                ],
              ],
            ),
          )
        else
          for (final item in bundle.orders)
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
                            item.displayTitle,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (item.statusText.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          _badge(item.statusText, _accent),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (item.orderCode.isNotEmpty)
                          _badge('Đơn #${item.orderCode}', _accent),
                        if (item.fromDate.isNotEmpty || item.toDate.isNotEmpty)
                          _badge(
                            '${item.fromDate} → ${item.toDate}',
                            const Color(0xFF0284C7),
                          ),
                        if (item.price > 0)
                          _badge(
                            _formatVnd(item.price),
                            const Color(0xFFD97706),
                          ),
                        if (item.contractNumber.isNotEmpty)
                          _badge(
                            'HĐ: ${item.contractNumber}',
                            const Color(0xFF7C3AED),
                          ),
                        if (item.registeredAt.isNotEmpty)
                          _badge('ĐK: ${item.registeredAt}', _accent),
                      ],
                    ),
                    if (item.note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        item.note,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (item.canDelete) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                          onPressed: _busy ? null : () => _deleteOrder(school, item),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Rút đơn'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildRegisterTab(
    BuildContext context,
    UniversityProfile school,
    DormBundle bundle,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (bundle.isCurrentlyStaying) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Đang lưu trú tại Ký túc xá',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tài khoản của bạn hiện đang hiệu lực hợp đồng ở Ký túc xá nên không thể đăng ký thêm phòng mới.',
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => setState(() => _tab = 0),
                  child: const Text('Xem đơn & Gia hạn KTX'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (bundle.isRegistrationClosed) {
      final cleanNotice = bundle.statusNotice
          .replaceAll(RegExp(r'\s*-\s*\.'), '.')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          LiquidGlassCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.event_busy_rounded,
                      color: Color(0xFFD97706),
                      size: 22,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chưa mở đợt đăng ký Ký túc xá',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  cleanNotice,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (bundle.fixedStartDate.isNotEmpty ||
                    bundle.fixedEndDate.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _badge(
                    'Kỳ lưu trú: ${bundle.fixedStartDate} → ${bundle.fixedEndDate}',
                    const Color(0xFF0284C7),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: () => setState(() => _tab = 0),
                      child: const Text('Xem đơn & Phòng KTX'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openWebFallback(school, register: true),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Kiểm tra trên Web'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thông tin người đăng ký',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Họ và tên *',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cmndCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'CCCD / CMND *',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: _pill(
                            label: 'Nam',
                            selected: _genderCode == 0,
                            onTap: () => setState(() => _genderCode = 0),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _pill(
                            label: 'Nữ',
                            selected: _genderCode == 1,
                            onTap: () => setState(() => _genderCode = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Điện thoại *',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _dobCtrl,
                      decoration: InputDecoration(
                        labelText: 'Ngày sinh',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email *',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              if (bundle.residentTypes.isNotEmpty) ...[
                const SizedBox(height: 10),
                _pickerField(
                  label: 'Đối tượng lưu trú',
                  valueText: _residentType?.name ?? '',
                  onTap: () => _pickOption(
                    title: 'Chọn đối tượng lưu trú',
                    options: bundle.residentTypes,
                    onSelected: (v) => _residentType = v,
                  ),
                ),
              ],
              if (bundle.priorityTypes.isNotEmpty) ...[
                const SizedBox(height: 10),
                _pickerField(
                  label: 'Diện ưu tiên (nếu có)',
                  valueText: _priorityType?.name ?? '',
                  onTap: () => _pickOption(
                    title: 'Chọn diện ưu tiên',
                    options: bundle.priorityTypes,
                    allowClear: true,
                    onSelected: (v) => _priorityType = v,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thời gian & Loại phòng',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              if (bundle.isFixedDateRange &&
                  (bundle.fixedStartDate.isNotEmpty ||
                      bundle.fixedEndDate.isNotEmpty)) ...[
                const SizedBox(height: 6),
                Text(
                  'Áp dụng cố định theo đợt mở ĐK: ${bundle.fixedStartDate} → ${bundle.fixedEndDate}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _accent,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _pickerField(
                      label: 'Từ ngày',
                      valueText: _formatDmy(_fromDate),
                      icon: Icons.calendar_today_rounded,
                      onTap: bundle.isFixedDateRange
                          ? null
                          : () => _pickDate(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _pickerField(
                      label: 'Đến ngày',
                      valueText: _formatDmy(_toDate),
                      icon: Icons.calendar_today_rounded,
                      onTap: bundle.isFixedDateRange
                          ? null
                          : () => _pickDate(isStart: false),
                    ),
                  ),
                ],
              ),
              if (bundle.roomQualities.isNotEmpty) ...[
                const SizedBox(height: 10),
                _pickerField(
                  label: 'Chất lượng phòng',
                  valueText: _roomQuality?.name ?? '',
                  onTap: () => _pickOption(
                    title: 'Chọn chất lượng phòng',
                    options: bundle.roomQualities,
                    allowClear: true,
                    onSelected: (v) => _roomQuality = v,
                  ),
                ),
              ],
              if (bundle.isWholeRoomMode) ...[
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đăng ký nguyên phòng'),
                  value: _isWholeRoom,
                  onChanged: (v) => setState(() => _isWholeRoom = v),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: bundle.isOpenWithoutDate
                    ? FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _submitRegistration(school, bundle),
                        icon: const Icon(Icons.send_rounded),
                        label: Text(_busy ? 'Đang gửi...' : 'Gửi đơn đăng ký KTX'),
                      )
                    : FilledButton.icon(
                        onPressed: _searchingRooms
                            ? null
                            : () => _searchRooms(school, bundle),
                        icon: _searchingRooms
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search_rounded),
                        label: Text(
                          _searchingRooms ? 'Đang tìm phòng...' : 'Tìm phòng trống',
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (_searchedRooms) ...[
          const SizedBox(height: 12),
          if (_rooms.isEmpty)
            LiquidGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Text(
                'Không có phòng Ký túc xá nào còn chỗ theo tiêu chí đã chọn.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          else
            for (final room in _rooms)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LiquidGlassCard(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              room.displayName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          _badge(
                            room.capacity > 0
                                ? 'Trống ${room.availableSlots}/${room.capacity}'
                                : 'Còn ${room.availableSlots} chỗ',
                            room.availableSlots > 0
                                ? _accent
                                : const Color(0xFFDC2626),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (room.floor > 0)
                            _badge('Tầng ${room.floor}', const Color(0xFF0284C7)),
                          if (room.qualityName.isNotEmpty)
                            _badge(room.qualityName, const Color(0xFF7C3AED)),
                          if (room.genderText.isNotEmpty)
                            _badge(room.genderText, const Color(0xFF0D9488)),
                          if (room.price > 0)
                            _badge(
                              _formatVnd(room.price),
                              const Color(0xFFD97706),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.tonalIcon(
                          onPressed: _busy || room.availableSlots <= 0
                              ? null
                              : () => _submitRegistration(
                                    school,
                                    bundle,
                                    room: room,
                                  ),
                          icon: const Icon(Icons.bed_rounded, size: 18),
                          label: const Text('Đăng ký phòng này'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ],
    );
  }
}