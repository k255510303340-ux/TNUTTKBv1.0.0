// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase1_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

class PrerequisitesPage extends ConsumerStatefulWidget {
  const PrerequisitesPage({super.key});

  @override
  ConsumerState<PrerequisitesPage> createState() => _PrerequisitesPageState();
}

class _PrerequisitesPageState extends ConsumerState<PrerequisitesPage> {
  static const _accent = Color(0xFF0D9488);
  final _searchCtrl = TextEditingController();
  int? _selectedTypeValue;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  PrerequisiteTabBundle _resolveSelected(List<PrerequisiteTabBundle> bundles) {
    if (_selectedTypeValue != null) {
      for (final b in bundles) {
        if (b.type.value == _selectedTypeValue) return b;
      }
    }
    for (final b in bundles) {
      if (b.items.isNotEmpty) return b;
    }
    return bundles.first;
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundles = ref.watch(prerequisiteBundlesProvider);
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
                          'Môn học tiên quyết',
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
                            ref.invalidate(prerequisiteBundlesProvider),
                      ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'Môn tiên quyết (Web)',
                          targetRoute: '/#/montienquyet',
                          accentColor: _accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: LiquidGlassTextField(
                  controller: _searchCtrl,
                  hintText: 'Tìm mã môn hoặc tên môn...',
                  prefixIcon: Icons.search_rounded,
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: asyncBundles.when(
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
                              'Không tải được danh sách môn tiên quyết:\n$err',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            LiquidGlassButton(
                              label: 'Thử lại',
                              icon: Icons.refresh_rounded,
                              color: _accent,
                              onPressed: () =>
                                  ref.invalidate(prerequisiteBundlesProvider),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (bundles) {
                    if (bundles.isEmpty) {
                      return const Center(
                        child: Text('Chưa có dữ liệu môn học tiên quyết.'),
                      );
                    }
                    final active = _resolveSelected(bundles);
                    final q = _query.trim().toLowerCase();
                    final filtered = active.items.where((item) {
                      if (q.isEmpty) return true;
                      return item.registerCode.toLowerCase().contains(q) ||
                          item.registerName.toLowerCase().contains(q) ||
                          item.requiredCode.toLowerCase().contains(q) ||
                          item.requiredName.toLowerCase().contains(q);
                    }).toList();

                    return Column(
                      children: [
                        SizedBox(
                          height: 44,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: bundles.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final b = bundles[i];
                              final selected =
                                  b.type.value == active.type.value;
                              return ChoiceChip(
                                selected: selected,
                                label: Text(
                                  '${b.type.label} (${b.items.length})',
                                ),
                                onSelected: (_) => setState(
                                  () => _selectedTypeValue = b.type.value,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: () async {
                              final _ = await ref
                                  .refresh(prerequisiteBundlesProvider.future);
                            },
                            child: filtered.isEmpty
                                ? ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.all(24),
                                    children: [
                                      const SizedBox(height: 40),
                                      LiquidGlassCard(
                                        borderRadius: 20,
                                        padding: const EdgeInsets.all(18),
                                        child: Column(
                                          children: [
                                            Icon(
                                              Icons.account_tree_outlined,
                                              size: 36,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              q.isEmpty
                                                  ? 'Không có môn thuộc nhóm "${active.type.label}".'
                                                  : 'Không tìm thấy môn khớp "$q".',
                                              textAlign: TextAlign.center,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                : ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      28,
                                    ),
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (_, i) => _PrerequisiteCard(
                                      item: filtered[i],
                                      relationLabel: active.type.label,
                                    ),
                                  ),
                          ),
                        ),
                      ],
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

class _PrerequisiteCard extends StatelessWidget {
  final PrerequisiteCourseItem item;
  final String relationLabel;

  const _PrerequisiteCard({
    required this.item,
    required this.relationLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const reqColor = Color(0xFF0D9488);

    return LiquidGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _CodeBadge(
                code: item.registerCode,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.registerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: reqColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: reqColor.withValues(alpha: 0.28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.subdirectory_arrow_right_rounded,
                      size: 16,
                      color: reqColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Yêu cầu ($relationLabel)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: reqColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _CodeBadge(code: item.requiredCode, color: reqColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.requiredName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (item.block.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Khối: ${item.block}',
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  final String code;
  final Color color;

  const _CodeBadge({required this.code, required this.color});

  @override
  Widget build(BuildContext context) {
    if (code.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        code,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
