// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase2_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class WishlistRegistrationPage extends ConsumerStatefulWidget {
  const WishlistRegistrationPage({super.key});

  @override
  ConsumerState<WishlistRegistrationPage> createState() =>
      _WishlistRegistrationPageState();
}

class _WishlistRegistrationPageState
    extends ConsumerState<WishlistRegistrationPage> {
  static const _accent = Color(0xFFD97706);

  int _tab = 0; // 0 = Đã đăng ký, 1 = Đăng ký mới
  WishlistCourseOption? _selectedCourse;
  String? _selectedGroupId;
  final _reasonCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCourse(List<WishlistCourseOption> courses) async {
    final searchCtrl = TextEditingController();
    String query = '';

    final picked = await showModalBottomSheet<WishlistCourseOption>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final q = query.trim().toLowerCase();
          final matches = q.isEmpty
              ? courses
              : courses
                  .where(
                    (c) =>
                        c.maMon.toLowerCase().contains(q) ||
                        c.tenMon.toLowerCase().contains(q),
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
                      hintText: 'Tìm mã môn hoặc tên môn...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setModalState(() => query = v),
                  ),
                ),
                Expanded(
                  child: matches.isEmpty
                      ? const Center(child: Text('Không tìm thấy môn học.'))
                      : ListView.separated(
                          itemCount: matches.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final c = matches[i];
                            return ListTile(
                              title: Text(
                                c.tenMon,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                c.isCtdt ? c.maMon : '${c.maMon} • Ngoài CTĐT',
                              ),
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
      setState(() {
        _selectedCourse = picked;
        _selectedGroupId = null;
      });
    }
  }

  Future<void> _submit(WishlistBundle bundle) async {
    final course = _selectedCourse;
    if (course == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn môn học cần đăng ký.')),
      );
      return;
    }

    final courseGroups =
        bundle.groups.where((g) => g.maMon == course.maMon).toList();
    if (bundle.mustPickGroup &&
        courseGroups.isNotEmpty &&
        (_selectedGroupId == null || _selectedGroupId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn nhóm tổ học.')),
      );
      return;
    }

    if (bundle.checkCurriculum && !course.isCtdt) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cảnh báo CTĐT'),
          content: const Text(
            'Môn học này không nằm trong chương trình đào tạo của bạn. Vẫn muốn gửi nguyện vọng?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Vẫn gửi'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _busy = true);
    try {
      final school = ref.read(activeSchoolProvider);
      final isDemo = ref.read(isDemoSessionProvider);
      await ref.read(nativePhase2RepositoryProvider).saveWishlist(
            school,
            maMonHoc: course.maMon,
            idToHoc: _selectedGroupId ?? '',
            lyDo: _reasonCtrl.text,
            isDemo: isDemo,
          );
      if (!mounted) return;
      setState(() {
        _selectedCourse = null;
        _selectedGroupId = null;
        _reasonCtrl.clear();
        _tab = 0;
      });
      ref.invalidate(wishlistBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi đăng ký nguyện vọng thành công.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(WishlistRegisteredItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa nguyện vọng'),
        content: Text('Xác nhận xóa đăng ký nguyện vọng môn "${item.tenMon}"?'),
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
      final school = ref.read(activeSchoolProvider);
      final isDemo = ref.read(isDemoSessionProvider);
      await ref.read(nativePhase2RepositoryProvider).deleteWishlist(
            school,
            idMonNguyenVong: item.id,
            isDemo: isDemo,
          );
      if (!mounted) return;
      ref.invalidate(wishlistBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa môn nguyện vọng.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundle = ref.watch(wishlistBundleProvider);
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
                          'ĐK nguyện vọng',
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
                        onPressed: () => ref.invalidate(wishlistBundleProvider),
                      ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'ĐK nguyện vọng',
                          targetRoute: '/#/dknguyenvong',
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
                                  ref.invalidate(wishlistBundleProvider),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (bundle) {
                    final matchedGroups = _selectedCourse == null
                        ? const <WishlistGroupOption>[]
                        : bundle.groups
                            .where((g) => g.maMon == _selectedCourse!.maMon)
                            .toList();

                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(wishlistBundleProvider);
                        await ref.read(wishlistBundleProvider.future);
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        children: [
                          LiquidGlassCard(
                            borderRadius: 16,
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(
                                  bundle.isOpen
                                      ? Icons.check_circle_rounded
                                      : Icons.info_outline_rounded,
                                  color: bundle.isOpen
                                      ? const Color(0xFF16A34A)
                                      : _accent,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    bundle.isOpen
                                        ? 'Cổng đăng ký nguyện vọng đang mở.'
                                        : (bundle.noticeMessage.isNotEmpty
                                            ? bundle.noticeMessage
                                            : 'Ngoài thời gian đăng ký nguyện vọng.'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<int>(
                            segments: [
                              ButtonSegment(
                                value: 0,
                                icon: const Icon(Icons.list_alt_rounded),
                                label: Text(
                                  'Đã ĐK (${bundle.registered.length})',
                                ),
                              ),
                              const ButtonSegment(
                                value: 1,
                                icon: Icon(Icons.add_circle_outline_rounded),
                                label: Text('Đăng ký mới'),
                              ),
                            ],
                            selected: {_tab},
                            onSelectionChanged: (s) =>
                                setState(() => _tab = s.first),
                          ),
                          const SizedBox(height: 14),
                          if (_tab == 0)
                            ..._buildRegisteredList(bundle, scheme)
                          else
                            _buildFormCard(bundle, matchedGroups, scheme),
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

  List<Widget> _buildRegisteredList(
    WishlistBundle bundle,
    ColorScheme scheme,
  ) {
    if (bundle.registered.isEmpty) {
      return [
        LiquidGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.playlist_add_outlined,
                size: 42,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              const Text(
                'Chưa có môn nguyện vọng nào được đăng ký.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ];
    }

    return [
      for (final item in bundle.registered) ...[
        LiquidGlassCard(
          borderRadius: 18,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.tenMon.isNotEmpty ? item.tenMon : item.maMon,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            item.maMon,
                            if (item.nhomTo.isNotEmpty) 'Nhóm ${item.nhomTo}',
                            if (item.hocKy.isNotEmpty) 'HK ${item.hocKy}',
                          ].join(' • '),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.canDelete)
                    IconButton(
                      tooltip: 'Xóa nguyện vọng',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.red,
                      ),
                      onPressed: _busy ? null : () => _confirmDelete(item),
                    ),
                ],
              ),
              if (item.lyDo.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Lý do: ${item.lyDo}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  if (item.trangThai.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.trangThai,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _accent,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (item.ngayYeuCau.isNotEmpty)
                    Text(
                      NativePhase2Parsers.formatDateText(item.ngayYeuCau),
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
        const SizedBox(height: 10),
      ],
    ];
  }

  Widget _buildFormCard(
    WishlistBundle bundle,
    List<WishlistGroupOption> matchedGroups,
    ColorScheme scheme,
  ) {
    return LiquidGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Chọn môn học nguyện vọng',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            onPressed: (!bundle.isOpen || _busy || bundle.courses.isEmpty)
                ? null
                : () => _pickCourse(bundle.courses),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedCourse != null
                        ? '${_selectedCourse!.maMon} - ${_selectedCourse!.tenMon}'
                        : (bundle.courses.isEmpty
                            ? 'Không có danh sách môn mở nguyện vọng'
                            : 'Bấm để chọn môn học...'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.search_rounded),
              ],
            ),
          ),
          if (matchedGroups.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(
                  'wl_grp_${_selectedCourse?.maMon}_$_selectedGroupId'),
              initialValue: _selectedGroupId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: bundle.mustPickGroup
                    ? 'Nhóm / Tổ học *'
                    : 'Nhóm / Tổ học (tùy chọn)',
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final g in matchedGroups)
                  DropdownMenuItem(
                    value: g.idToHoc,
                    child: Text(g.label),
                  ),
              ],
              onChanged: (!bundle.isOpen || _busy)
                  ? null
                  : (v) => setState(() => _selectedGroupId = v),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _reasonCtrl,
            enabled: bundle.isOpen && !_busy,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Lý do đăng ký (nếu có)',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: (!bundle.isOpen || _busy) ? null : () => _submit(bundle),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(
              _busy
                  ? 'Đang xử lý...'
                  : (bundle.isOpen
                      ? 'Gửi đăng ký nguyện vọng'
                      : 'Ngoài thời gian đăng ký'),
            ),
          ),
        ],
      ),
    );
  }
}
