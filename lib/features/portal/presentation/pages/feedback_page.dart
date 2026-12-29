// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase2_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';
import 'package:tnut_student_app/features/portal/webview/portal_quick_launcher.dart';

enum _FeedbackFilter { all, replied, pending }

class FeedbackPage extends ConsumerStatefulWidget {
  const FeedbackPage({super.key});

  @override
  ConsumerState<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends ConsumerState<FeedbackPage> {
  static const _accent = Color(0xFF4F46E5);
  _FeedbackFilter _filter = _FeedbackFilter.all;

  Future<void> _openComposeSheet(List<FeedbackCategory> categories) async {
    final user = ref.read(authControllerProvider).user;
    final school = ref.read(activeSchoolProvider);
    final isDemo = ref.read(isDemoSessionProvider);

    final subjectCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String? selectedCatId = categories.isNotEmpty ? categories.first.id : null;
    bool submitting = false;
    String? localError;

    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Gửi ý kiến mới',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 14),
                    if (categories.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey('fb_cat_$selectedCatId'),
                        initialValue: selectedCatId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Phân loại ý kiến',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final c in categories)
                            DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: submitting
                            ? null
                            : (v) => setModalState(() => selectedCatId = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: subjectCtrl,
                      enabled: !submitting,
                      decoration: const InputDecoration(
                        labelText: 'Chủ đề *',
                        hintText: 'Ví dụ: Hỏi về lịch thi / học phí...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contentCtrl,
                      enabled: !submitting,
                      minLines: 4,
                      maxLines: 7,
                      decoration: const InputDecoration(
                        labelText: 'Nội dung góp ý *',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (localError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        localError!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              if (subjectCtrl.text.trim().isEmpty ||
                                  contentCtrl.text.trim().isEmpty) {
                                setModalState(() {
                                  localError =
                                      'Vui lòng nhập đầy đủ chủ đề và nội dung.';
                                });
                                return;
                              }
                              setModalState(() {
                                submitting = true;
                                localError = null;
                              });
                              try {
                                await ref
                                    .read(nativePhase2RepositoryProvider)
                                    .submitFeedback(
                                      school,
                                      categoryId: selectedCatId,
                                      subject: subjectCtrl.text,
                                      content: contentCtrl.text,
                                      studentId: user?.studentId ?? '',
                                      fullName: user?.fullName ?? '',
                                      isDemo: isDemo,
                                    );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } catch (e) {
                                setModalState(() {
                                  submitting = false;
                                  localError = e.toString();
                                });
                              }
                            },
                      icon: submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(submitting ? 'Đang gửi...' : 'Gửi ý kiến'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    subjectCtrl.dispose();
    contentCtrl.dispose();

    if (sent == true && mounted) {
      ref.invalidate(feedbackBundleProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi ý kiến thành công.')),
      );
    }
  }

  void _openDetailSheet(FeedbackItem item) {
    final school = ref.read(activeSchoolProvider);
    final isDemo = ref.read(isDemoSessionProvider);
    if (item.isReplied && !item.isReadByUser && item.id.isNotEmpty) {
      ref
          .read(nativePhase2RepositoryProvider)
          .markFeedbackRead(school, feedbackId: item.id, isDemo: isDemo);
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.92,
          minChildSize: 0.4,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(
                item.subject.isNotEmpty ? item.subject : '(Không có tiêu đề)',
                style: Theme.of(ctx)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (item.categoryName.isNotEmpty)
                    Chip(
                      label: Text(item.categoryName),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (item.sentDate.isNotEmpty)
                    Chip(
                      avatar: const Icon(Icons.schedule_rounded, size: 15),
                      label: Text(
                        NativePhase2Parsers.formatDateText(item.sentDate),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Nội dung đã gửi',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SelectableText(
                  item.content.isNotEmpty ? item.content : '—',
                  style: const TextStyle(height: 1.45),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Phản hồi từ nhà trường',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: item.isReplied ? const Color(0xFF16A34A) : _accent,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (item.isReplied
                          ? const Color(0xFF16A34A)
                          : scheme.onSurfaceVariant)
                      .withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      item.replyContent.isNotEmpty
                          ? item.replyContent
                          : 'Chưa có nội dung phản hồi.',
                      style: const TextStyle(height: 1.45),
                    ),
                    if (item.replyDate.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Trả lời lúc: ${NativePhase2Parsers.formatDateText(item.replyDate)}',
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
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final school = ref.watch(activeSchoolProvider);
    final asyncBundle = ref.watch(feedbackBundleProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButton: asyncBundle.maybeWhen(
        data: (bundle) => FloatingActionButton.extended(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          onPressed: () => _openComposeSheet(bundle.categories),
          icon: const Icon(Icons.edit_note_rounded),
          label: const Text('Gửi ý kiến'),
        ),
        orElse: () => null,
      ),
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
                          'Gửi ý kiến',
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
                        onPressed: () => ref.invalidate(feedbackBundleProvider),
                      ),
                      IconButton(
                        tooltip: 'Mở bản Web',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => PortalQuickLauncher.openPortalRoute(
                          context: context,
                          ref: ref,
                          school: school,
                          title: 'Gửi ý kiến',
                          targetRoute: '/#/gopykien',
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
                            Text(
                              err.toString(),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () =>
                                  ref.invalidate(feedbackBundleProvider),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  data: (bundle) {
                    final filtered = bundle.items.where((e) {
                      return switch (_filter) {
                        _FeedbackFilter.all => true,
                        _FeedbackFilter.replied => e.isReplied,
                        _FeedbackFilter.pending => !e.isReplied,
                      };
                    }).toList();

                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(feedbackBundleProvider);
                        await ref.read(feedbackBundleProvider.future);
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: Text(
                                    'Tất cả (${bundle.items.length})',
                                  ),
                                  selected: _filter == _FeedbackFilter.all,
                                  onSelected: (_) => setState(
                                    () => _filter = _FeedbackFilter.all,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Text(
                                    'Đã trả lời (${bundle.items.where((e) => e.isReplied).length})',
                                  ),
                                  selected: _filter == _FeedbackFilter.replied,
                                  onSelected: (_) => setState(
                                    () => _filter = _FeedbackFilter.replied,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: Text(
                                    'Chờ phản hồi (${bundle.items.where((e) => !e.isReplied).length})',
                                  ),
                                  selected: _filter == _FeedbackFilter.pending,
                                  onSelected: (_) => setState(
                                    () => _filter = _FeedbackFilter.pending,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (filtered.isEmpty)
                            LiquidGlassCard(
                              borderRadius: 20,
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.forum_outlined,
                                    size: 42,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Chưa có ý kiến nào trong mục này.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (final item in filtered) ...[
                              LiquidGlassCard(
                                borderRadius: 18,
                                padding: const EdgeInsets.all(14),
                                onTap: () => _openDetailSheet(item),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.subject.isNotEmpty
                                                ? item.subject
                                                : '(Không có tiêu đề)',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: (item.isReplied
                                                    ? const Color(0xFF16A34A)
                                                    : const Color(0xFFD97706))
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            item.isReplied
                                                ? 'Đã trả lời'
                                                : 'Chờ duyệt',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: item.isReplied
                                                  ? const Color(0xFF16A34A)
                                                  : const Color(0xFFD97706),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (item.content.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        item.content,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        if (item.categoryName.isNotEmpty)
                                          Expanded(
                                            child: Text(
                                              item.categoryName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: _accent,
                                              ),
                                            ),
                                          )
                                        else
                                          const Spacer(),
                                        Text(
                                          NativePhase2Parsers.formatDateText(
                                            item.sentDate,
                                          ),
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
