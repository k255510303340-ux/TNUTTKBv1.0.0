import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/notifications/schedule_reminder_service.dart';
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';
import 'package:tnut_student_app/features/portal/presentation/portal_providers.dart';

const List<String> _kShortWeekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
const List<String> _kDayChipValues = [
  'Thứ 2',
  'Thứ 3',
  'Thứ 4',
  'Thứ 5',
  'Thứ 6',
  'Thứ 7',
  'CN',
];
const List<String> _kFullWeekdays = [
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Chuyển chuỗi thứ sang DateTime.weekday (1 = Thứ 2 ... 7 = CN).
int? _normalizeWeekday(String raw) {
  final text = raw.trim().toLowerCase();
  if (text.isEmpty) return null;
  if (text == 'cn' ||
      text.contains('chủ nhật') ||
      text.contains('chu nhat') ||
      text == '8' ||
      RegExp(r'^(?:thứ|thu|t)\s*8$').hasMatch(text)) {
    return DateTime.sunday;
  }
  final m = RegExp(r'(?:thứ|thu|t)\s*([2-7])').firstMatch(text);
  if (m != null) return int.parse(m.group(1)!) - 1;
  final d = RegExp(r'^([2-7])$').firstMatch(text);
  if (d != null) return int.parse(d.group(1)!) - 1;
  if (text.startsWith('mon')) return DateTime.monday;
  if (text.startsWith('tue')) return DateTime.tuesday;
  if (text.startsWith('wed')) return DateTime.wednesday;
  if (text.startsWith('thu')) return DateTime.thursday;
  if (text.startsWith('fri')) return DateTime.friday;
  if (text.startsWith('sat')) return DateTime.saturday;
  if (text.startsWith('sun')) return DateTime.sunday;
  return null;
}

DateTime? _parseStudyDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final dmy = RegExp(r'(\d{1,2})[/\-](\d{1,2})[/\-](20\d{2})').firstMatch(text);
  if (dmy != null) {
    final day = int.parse(dmy.group(1)!);
    final month = int.parse(dmy.group(2)!);
    final year = int.parse(dmy.group(3)!);
    return DateTime(year, month, day);
  }

  final ymd = RegExp(r'(20\d{2})[/\-](\d{1,2})[/\-](\d{1,2})').firstMatch(text);
  if (ymd != null) {
    final year = int.parse(ymd.group(1)!);
    final month = int.parse(ymd.group(2)!);
    final day = int.parse(ymd.group(3)!);
    return DateTime(year, month, day);
  }
  return null;
}

({DateTime? start, DateTime? end}) _parseWeekRangeFromLabel(String label) {
  final matches = RegExp(r'(\d{1,2})[/\-](\d{1,2})[/\-](20\d{2})')
      .allMatches(label)
      .toList();
  if (matches.length >= 2) {
    final s = DateTime(
      int.parse(matches[0].group(3)!),
      int.parse(matches[0].group(2)!),
      int.parse(matches[0].group(1)!),
    );
    final e = DateTime(
      int.parse(matches[1].group(3)!),
      int.parse(matches[1].group(2)!),
      int.parse(matches[1].group(1)!),
    );
    return (start: s, end: e);
  }
  return (start: null, end: null);
}

({int start, int end}) _parsePeriodRange(ScheduleItem item) {
  final fallbackStart =
      item.resolvedStartPeriod > 0 ? item.resolvedStartPeriod : 1;
  // Loại bỏ phần giờ trong ngoặc VD "(07:00 - 09:35)" để không nhận nhầm số giờ làm tiết
  final cleaned = item.periods
      .replaceAll(RegExp(r'\d{1,2}:\d{2}'), '')
      .replaceAll(RegExp(r'\(\s*-\s*\)'), '')
      .trim();

  final rangeMatch = RegExp(
    r'(\d{1,2})\s*(?:[-–—~→>]|đến|to)\s*(\d{1,2})',
    caseSensitive: false,
  ).firstMatch(cleaned);
  if (rangeMatch != null) {
    final a = int.parse(rangeMatch.group(1)!);
    final b = int.parse(rangeMatch.group(2)!);
    final s = math.min(a, b).clamp(1, 16);
    final e = math.max(a, b).clamp(s, 16);
    return (start: s, end: e);
  }

  final durMatch =
      RegExp(r'(\d{1,2})\s*tiết', caseSensitive: false).firstMatch(cleaned);
  final nums = RegExp(r'\d{1,2}')
      .allMatches(cleaned)
      .map((m) => int.parse(m.group(0)!))
      .where((n) => n >= 1 && n <= 16)
      .toList();

  if (cleaned.contains(',') && nums.length >= 2) {
    final s = nums.reduce(math.min).clamp(1, 16);
    final e = nums.reduce(math.max).clamp(s, 16);
    return (start: s, end: e);
  }

  final compactMatch = RegExp(r'^([1-9]{2,6})$').firstMatch(cleaned);
  if (compactMatch != null) {
    final digits = compactMatch.group(1)!.split('').map(int.parse).toList();
    bool ascending = true;
    for (int i = 1; i < digits.length; i++) {
      if (digits[i] != digits[i - 1] + 1) {
        ascending = false;
        break;
      }
    }
    if (ascending) {
      return (start: digits.first, end: digits.last);
    }
  }

  if (durMatch != null && nums.length >= 2) {
    final duration = int.parse(durMatch.group(1)!);
    final s = fallbackStart.clamp(1, 16);
    final e = (s + duration - 1).clamp(s, 16);
    return (start: s, end: e);
  }

  final s = fallbackStart.clamp(1, 16);
  return (start: s, end: s);
}

String _formatShortDate(DateTime d) {
  final day = d.day.toString().padLeft(2, '0');
  final month = d.month.toString().padLeft(2, '0');
  return '$day/$month';
}

String _formatVietnameseFullDate(DateTime d) {
  return '${_kFullWeekdays[d.weekday - 1]}, ${_formatShortDate(d)}/${d.year}';
}

Color _subjectHueColor(String key,
    {required bool isDark, required bool accent}) {
  int hash = 0;
  for (final code in key.codeUnits) {
    hash = ((hash * 31) + code) & 0x7fffffff;
  }
  const hues = <double>[215, 195, 162, 265, 28, 338, 140, 240, 12, 182];
  final hue = hues[hash % hues.length];
  if (accent) {
    return HSLColor.fromAHSL(1, hue, isDark ? 0.68 : 0.72, isDark ? 0.64 : 0.42)
        .toColor();
  }
  return HSLColor.fromAHSL(1, hue, isDark ? 0.36 : 0.70, isDark ? 0.24 : 0.93)
      .toColor();
}

class ScheduleTab extends ConsumerStatefulWidget {
  const ScheduleTab({super.key});

  @override
  ConsumerState<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends ConsumerState<ScheduleTab> {
  static const _allWeeksValue = '__ALL__';
  static const _days = ['Tất cả', ..._kDayChipValues];

  String? _selectedWeek;
  bool _isGridMode = true;
  String? _lastSyncedSignature;
  int _scrollTodaySignal = 0;

  // Cache để tránh tính lại danh sách tuần và số buổi hôm nay mỗi lần bấm nút
  List<ScheduleItem>? _cachedItems;
  DateTime? _cachedToday;
  List<String> _cachedWeeks = const [];
  String _cachedDefaultWeek = _allWeeksValue;
  Map<String, ({DateTime? start, DateTime? end})> _cachedWeekRanges = const {};
  int _cachedTodayCount = 0;

  void _ensureCache(List<ScheduleItem> items, DateTime today) {
    if (identical(_cachedItems, items) && _cachedToday == today) return;
    _cachedItems = items;
    _cachedToday = today;

    final weeks = <String>[];
    final seen = <String>{};
    final ranges = <String, ({DateTime? start, DateTime? end})>{};

    for (final item in items) {
      final w = item.weekLabel;
      if (w.isNotEmpty && seen.add(w)) {
        weeks.add(w);
        DateTime? s =
            item.weekStart != null ? _dateOnly(item.weekStart!) : null;
        DateTime? e = item.weekEnd != null ? _dateOnly(item.weekEnd!) : null;
        if (s == null || e == null) {
          final parsed = _parseWeekRangeFromLabel(w);
          s ??= parsed.start;
          e ??= parsed.end;
        }
        ranges[w] = (start: s, end: e);
      }
    }

    _cachedWeeks = weeks;
    _cachedWeekRanges = ranges;
    _cachedDefaultWeek = _pickDefaultWeek(weeks, ranges, today);
    _cachedTodayCount = _countClassesToday(items, _cachedDefaultWeek, today);
  }

  String _pickDefaultWeek(
    List<String> weeks,
    Map<String, ({DateTime? start, DateTime? end})> ranges,
    DateTime today,
  ) {
    if (weeks.isEmpty) return _allWeeksValue;

    // 1. Tuần chứa ngày hôm nay
    for (final w in weeks) {
      final r = ranges[w];
      final start = r?.start;
      final end = r?.end;
      if (start != null &&
          end != null &&
          !today.isBefore(start) &&
          !today.isAfter(end)) {
        return w;
      }
    }

    // 2. Tuần sắp tới gần nhất
    String? earliestUpcoming;
    DateTime? earliestEnd;
    String? latestPast;
    DateTime? latestEnd;

    for (final w in weeks) {
      final end = ranges[w]?.end;
      if (end == null) continue;
      if (!end.isBefore(today)) {
        if (earliestEnd == null || end.isBefore(earliestEnd)) {
          earliestEnd = end;
          earliestUpcoming = w;
        }
      } else {
        if (latestEnd == null || end.isAfter(latestEnd)) {
          latestEnd = end;
          latestPast = w;
        }
      }
    }

    if (earliestUpcoming != null) return earliestUpcoming;
    if (latestPast != null) return latestPast;
    return weeks.first;
  }

  bool _isItemToday(ScheduleItem item, String defaultWeek, DateTime today) {
    final parsedDate = _parseStudyDate(item.studyDate);
    if (parsedDate != null) {
      return parsedDate == today;
    }
    if (item.weekLabel.isNotEmpty && item.weekLabel == defaultWeek) {
      return _normalizeWeekday(item.dayOfWeek) == today.weekday;
    }
    return false;
  }

  int _countClassesToday(
    List<ScheduleItem> items,
    String defaultWeek,
    DateTime today,
  ) {
    int count = 0;
    final seen = <String>{};
    for (final item in items) {
      if (!_isItemToday(item, defaultWeek, today)) continue;
      final key =
          '${item.subjectCode}|${item.subjectName}|${item.periods}|${item.room}';
      if (seen.add(key)) count++;
    }
    return count;
  }

  List<ScheduleItem> _deduplicateSemester(List<ScheduleItem> items) {
    final unique = <ScheduleItem>[];
    final seen = <String>{};
    for (final item in items) {
      final key =
          '${item.dayOfWeek}|${item.periods}|${item.subjectCode}|${item.subjectName}|${item.room}';
      if (seen.add(key)) {
        unique.add(item);
      }
    }
    return unique;
  }

  void _jumpToToday(String defaultWeek, DateTime today) {
    final todayChip = _kDayChipValues[today.weekday - 1];
    setState(() {
      _selectedWeek = defaultWeek;
      _scrollTodaySignal++;
    });
    if (!_isGridMode) {
      ref.read(selectedDayProvider.notifier).state = todayChip;
    }
  }

  void _maybeSyncReminders(
    List<ScheduleItem> items,
    ReminderSettings settings,
  ) {
    if (!settings.enabled || items.isEmpty) return;
    final signature =
        '${settings.minutesBefore}|${items.length}|${items.first.subjectCode}|${items.last.studyDate}';
    if (_lastSyncedSignature == signature) return;
    _lastSyncedSignature = signature;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(reminderSettingsProvider.notifier).syncIfEnabled(items);
    });
  }

  void _showReminderSheet(BuildContext context, List<ScheduleItem> items) {
    final messenger = ScaffoldMessenger.of(context);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (ctx, sheetRef, _) {
            final settings = sheetRef.watch(reminderSettingsProvider);
            final notifier = sheetRef.read(reminderSettingsProvider.notifier);
            final scheme = Theme.of(ctx).colorScheme;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.notifications_active_outlined,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Nhắc lịch học tự động',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bật thông báo trước giờ vào lớp'),
                      subtitle: Text(
                        settings.enabled
                            ? (settings.scheduledCount > 0
                                ? 'Đang đặt lịch cho ${settings.scheduledCount} buổi học trong 14 ngày tới.'
                                : 'Đang bật (tự động cập nhật khi có buổi học trong 14 ngày tới).')
                            : 'Bật để điện thoại tự nhắc theo khung 8 tiết TNUT.',
                      ),
                      value: settings.enabled,
                      onChanged: (val) async {
                        final msg = await notifier.setEnabled(val, items);
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(content: Text(msg)));
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Nhắc trước giờ học',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final mins in const [15, 30, 45, 60])
                          ChoiceChip(
                            label: Text('$mins phút'),
                            selected: settings.minutesBefore == mins,
                            onSelected: (_) async {
                              final msg =
                                  await notifier.setMinutesBefore(mins, items);
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(content: Text(msg)));
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await ScheduleReminderService.instance
                              .showTestNotification(
                            minutesBefore: settings.minutesBefore,
                          );
                        },
                        icon: const Icon(Icons.send_outlined, size: 18),
                        label: const Text('Gửi thông báo thử ngay'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showScheduleDetail(BuildContext context, ScheduleItem item) {
    final scheme = Theme.of(context).colorScheme;
    final timeRange = item.resolvedTimeRange;
    final periodText =
        timeRange.isNotEmpty ? '${item.periods} ($timeRange)' : item.periods;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.subjectCode.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.subjectCode,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  item.subjectName,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                _DetailRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Ngày học',
                  value: [
                    item.dayOfWeek,
                    if (item.studyDate.isNotEmpty) item.studyDate,
                  ].join(' • '),
                ),
                _DetailRow(
                  icon: Icons.schedule_outlined,
                  label: 'Tiết & Giờ học',
                  value: periodText,
                ),
                _DetailRow(
                  icon: Icons.room_outlined,
                  label: 'Phòng học',
                  value: item.room,
                ),
                _DetailRow(
                  icon: Icons.person_outline,
                  label: 'Giảng viên',
                  value: item.lecturer,
                ),
                if (item.classGroup.isNotEmpty)
                  _DetailRow(
                    icon: Icons.groups_outlined,
                    label: 'Nhóm / Tổ',
                    value: item.classGroup,
                  ),
                if (item.weekLabel.isNotEmpty)
                  _DetailRow(
                    icon: Icons.date_range_outlined,
                    label: 'Tuần học',
                    value: item.weekLabel,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(schedulesProvider);
    final selectedDay = ref.watch(selectedDayProvider);
    final reminderSettings = ref.watch(reminderSettingsProvider);
    final scheme = Theme.of(context).colorScheme;
    final today = _dateOnly(DateTime.now());
    final todayChip = _kDayChipValues[today.weekday - 1];

    return RefreshIndicator(
      onRefresh: () async {
        _lastSyncedSignature = null;
        _cachedItems = null;
        final _ = await ref.refresh(schedulesProvider.future);
      },
      child: asyncData.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => _ErrorView(
          message: 'Lỗi tải TKB: $err',
          onRetry: () => ref.invalidate(schedulesProvider),
        ),
        data: (items) {
          _maybeSyncReminders(items, reminderSettings);
          _ensureCache(items, today);

          final weeks = _cachedWeeks;
          final defaultWeek = _cachedDefaultWeek;
          final hasValidSelection = _selectedWeek == _allWeeksValue ||
              (_selectedWeek != null && weeks.contains(_selectedWeek));
          final activeWeek = hasValidSelection ? _selectedWeek! : defaultWeek;

          final byWeek = (weeks.isEmpty || activeWeek == _allWeeksValue)
              ? _deduplicateSemester(items)
              : items.where((e) => e.weekLabel == activeWeek).toList();

          final activeWeekRange = activeWeek != _allWeeksValue
              ? _cachedWeekRanges[activeWeek]
              : null;
          final activeWeekStart = activeWeekRange?.start;
          final activeWeekEnd = activeWeekRange?.end;
          final isCurrentWeekSelected = activeWeek == defaultWeek ||
              (activeWeekStart != null &&
                  activeWeekEnd != null &&
                  !today.isBefore(activeWeekStart) &&
                  !today.isAfter(activeWeekEnd));

          final isViewingToday = _isGridMode
              ? isCurrentWeekSelected
              : (isCurrentWeekSelected &&
                  (selectedDay == 'Tất cả' || selectedDay == todayChip));

          final selectedDayNum =
              selectedDay == 'Tất cả' ? null : _normalizeWeekday(selectedDay);
          final filtered = (selectedDayNum == null
              ? List<ScheduleItem>.from(byWeek)
              : byWeek
                  .where(
                      (e) => _normalizeWeekday(e.dayOfWeek) == selectedDayNum)
                  .toList())
            ..sort((a, b) {
              final d = a.dayOrder.compareTo(b.dayOrder);
              if (d != 0) return d;
              final p = a.resolvedStartPeriod.compareTo(b.resolvedStartPeriod);
              if (p != 0) return p;
              return a.subjectName.compareTo(b.subjectName);
            });

          final weekIdx = weeks.indexOf(activeWeek);

          return Column(
            children: [
              // Banner cố định giúp nhìn vào là biết ngay hôm nay thứ mấy, có mấy buổi học
              _TodayBanner(
                today: today,
                classCountToday: items.isEmpty ? null : _cachedTodayCount,
                isViewingToday: isViewingToday,
                onJumpToToday: () => _jumpToToday(defaultWeek, today),
              ),
              if (weeks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        tooltip: 'Tuần trước',
                        onPressed: weekIdx > 0
                            ? () => setState(
                                () => _selectedWeek = weeks[weekIdx - 1])
                            : null,
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isCurrentWeekSelected
                                  ? scheme.primary.withValues(alpha: 0.45)
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: activeWeek,
                              isExpanded: true,
                              items: [
                                for (final w in weeks)
                                  DropdownMenuItem(
                                    value: w,
                                    child: Text(
                                      w == defaultWeek ? '$w (Hiện tại)' : w,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                const DropdownMenuItem(
                                  value: _allWeeksValue,
                                  child: Text(
                                    'Cả học kỳ (đã gộp trùng)',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedWeek = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        tooltip: 'Tuần sau',
                        onPressed: (weekIdx >= 0 && weekIdx < weeks.length - 1)
                            ? () => setState(
                                () => _selectedWeek = weeks[weekIdx + 1])
                            : null,
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 6),
                child: Row(
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('Bảng'),
                          icon: Icon(Icons.grid_view_rounded, size: 18),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('Danh sách'),
                          icon: Icon(Icons.view_agenda_outlined, size: 18),
                        ),
                      ],
                      selected: {_isGridMode},
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onSelectionChanged: (sel) {
                        setState(() => _isGridMode = sel.first);
                      },
                    ),
                    const Spacer(),
                    if (weeks.isNotEmpty && !isCurrentWeekSelected)
                      IconButton(
                        tooltip: 'Về tuần hiện tại',
                        onPressed: () => _jumpToToday(defaultWeek, today),
                        icon: const Icon(Icons.today, size: 20),
                      ),
                    ActionChip(
                      avatar: Icon(
                        reminderSettings.enabled
                            ? Icons.notifications_active
                            : Icons.notifications_off_outlined,
                        size: 16,
                        color: reminderSettings.enabled
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                      label: Text(
                        reminderSettings.enabled
                            ? '${reminderSettings.minutesBefore}p'
                            : 'Nhắc',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: reminderSettings.enabled
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      backgroundColor: reminderSettings.enabled
                          ? scheme.primaryContainer
                          : null,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showReminderSheet(context, items),
                    ),
                  ],
                ),
              ),
              if (!_isGridMode)
                SizedBox(
                  height: 50,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    itemCount: _days.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final day = _days[i];
                      final isTodayChip = day == todayChip;
                      return ChoiceChip(
                        label: Text(isTodayChip ? '$day • Nay' : day),
                        selected: day == selectedDay,
                        side: isTodayChip
                            ? BorderSide(
                                color: scheme.primary,
                                width: 1.4,
                              )
                            : null,
                        onSelected: (_) =>
                            ref.read(selectedDayProvider.notifier).state = day,
                      );
                    },
                  ),
                ),
              Expanded(
                child: items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 110),
                          Center(
                            child: Text('Chưa có lịch học trong học kỳ này.'),
                          ),
                        ],
                      )
                    : (_isGridMode
                        ? _TimetableGridView(
                            items: byWeek,
                            weekStart: activeWeekStart,
                            today: today,
                            highlightTodayColumn: isCurrentWeekSelected,
                            scrollTodaySignal: _scrollTodaySignal,
                            onTapItem: (item) =>
                                _showScheduleDetail(context, item),
                          )
                        : (filtered.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 110),
                                  Center(
                                    child: Text(
                                      'Không có lịch học trong ngày này.',
                                    ),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) {
                                  final item = filtered[i];
                                  final isToday = _isItemToday(
                                    item,
                                    defaultWeek,
                                    today,
                                  );
                                  final wdNum =
                                      _normalizeWeekday(item.dayOfWeek);
                                  final badge = wdNum != null
                                      ? _kShortWeekdays[wdNum - 1]
                                      : '?';
                                  final timeRange = item.resolvedTimeRange;
                                  final datePart =
                                      (activeWeek != _allWeeksValue &&
                                              item.studyDate.isNotEmpty)
                                          ? ' • ${item.studyDate}'
                                          : '';
                                  return RepaintBoundary(
                                    child: Card(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: isToday
                                            ? BorderSide(
                                                color: scheme.primary,
                                                width: 1.5,
                                              )
                                            : BorderSide.none,
                                      ),
                                      child: ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 6,
                                        ),
                                        onTap: () =>
                                            _showScheduleDetail(context, item),
                                        leading: CircleAvatar(
                                          backgroundColor: isToday
                                              ? scheme.primary
                                              : scheme.primaryContainer,
                                          child: Text(
                                            badge,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: isToday
                                                  ? scheme.onPrimary
                                                  : scheme.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                        title: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.subjectName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            if (isToday)
                                              Container(
                                                margin: const EdgeInsets.only(
                                                    left: 8),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: scheme.primary
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                                child: Text(
                                                  'Hôm nay',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: scheme.primary,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        subtitle: Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 2,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  if (timeRange.isNotEmpty) ...[
                                                    Icon(
                                                      Icons.schedule_outlined,
                                                      size: 14,
                                                      color: scheme.primary,
                                                    ),
                                                    Text(
                                                      timeRange,
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: scheme.primary,
                                                      ),
                                                    ),
                                                    const Text('•'),
                                                  ],
                                                  Text(
                                                    '${item.periods}$datePart',
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Phòng: ${item.room} • GV: ${item.lecturer}',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ))),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TodayBanner extends StatelessWidget {
  final DateTime today;
  final int? classCountToday;
  final bool isViewingToday;
  final VoidCallback onJumpToToday;

  const _TodayBanner({
    required this.today,
    required this.classCountToday,
    required this.isViewingToday,
    required this.onJumpToToday,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateText = _formatVietnameseFullDate(today);
    final subtitle = classCountToday == null
        ? dateText
        : classCountToday == 0
            ? '$dateText • Không có lịch học'
            : '$dateText • $classCountToday buổi học';

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isViewingToday
              ? scheme.primary.withValues(alpha: 0.12)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isViewingToday
                ? scheme.primary.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: Text(
                today.day.toString(),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hôm nay',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!isViewingToday)
              TextButton.icon(
                onPressed: onJumpToToday,
                icon: const Icon(Icons.today_rounded, size: 16),
                label: const Text('Về hôm nay'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _kShortWeekdays[today.weekday - 1],
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlacedItem {
  final ScheduleItem item;
  final int start;
  final int end;
  final int lane;
  final int laneCount;

  const _PlacedItem({
    required this.item,
    required this.start,
    required this.end,
    required this.lane,
    required this.laneCount,
  });
}

class _TimetableGridView extends StatefulWidget {
  final List<ScheduleItem> items;
  final DateTime? weekStart;
  final DateTime today;
  final bool highlightTodayColumn;
  final int scrollTodaySignal;
  final ValueChanged<ScheduleItem> onTapItem;

  const _TimetableGridView({
    required this.items,
    required this.weekStart,
    required this.today,
    required this.highlightTodayColumn,
    required this.scrollTodaySignal,
    required this.onTapItem,
  });

  @override
  State<_TimetableGridView> createState() => _TimetableGridViewState();
}

class _TimetableGridViewState extends State<_TimetableGridView> {
  static const double _periodColWidth = 42;
  static const double _headerHeight = 48;
  static const double _periodHeight = 60;
  static const double _minDayColWidth = 82;

  final ScrollController _headerHController = ScrollController();
  final ScrollController _bodyHController = ScrollController();
  double _lastDayColWidth = _minDayColWidth;

  @override
  void initState() {
    super.initState();
    _bodyHController.addListener(_syncHeaderScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  @override
  void didUpdateWidget(covariant _TimetableGridView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollTodaySignal != oldWidget.scrollTodaySignal ||
        widget.weekStart != oldWidget.weekStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
    }
  }

  void _syncHeaderScroll() {
    if (!_headerHController.hasClients || !_bodyHController.hasClients) return;
    final target = _bodyHController.offset;
    if ((_headerHController.offset - target).abs() > 0.5) {
      _headerHController.jumpTo(target);
    }
  }

  void _scrollToToday() {
    if (!mounted || !_bodyHController.hasClients) return;
    if (!widget.highlightTodayColumn) return;
    final maxScroll = _bodyHController.position.maxScrollExtent;
    if (maxScroll <= 0) return;

    final colIndex = widget.today.weekday - 1;
    final viewport = _bodyHController.position.viewportDimension;
    final desired =
        (colIndex * _lastDayColWidth) - (viewport - _lastDayColWidth) / 2;
    _bodyHController.animateTo(
      desired.clamp(0.0, maxScroll),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _bodyHController.removeListener(_syncHeaderScroll);
    _headerHController.dispose();
    _bodyHController.dispose();
    super.dispose();
  }

  List<_PlacedItem> _layoutDayItems(List<ScheduleItem> dayItems) {
    if (dayItems.isEmpty) return const [];
    final entries = [
      for (final item in dayItems) (item: item, range: _parsePeriodRange(item)),
    ]..sort((a, b) {
        final s = a.range.start.compareTo(b.range.start);
        if (s != 0) return s;
        return b.range.end.compareTo(a.range.end);
      });

    final result = <_PlacedItem>[];
    int i = 0;
    while (i < entries.length) {
      int clusterEnd = entries[i].range.end;
      int j = i + 1;
      while (j < entries.length && entries[j].range.start <= clusterEnd) {
        clusterEnd = math.max(clusterEnd, entries[j].range.end);
        j++;
      }

      final cluster = entries.sublist(i, j);
      final laneEnds = <int>[];
      final assignedLanes = <int>[];

      for (final entry in cluster) {
        int chosen = -1;
        for (int l = 0; l < laneEnds.length; l++) {
          if (laneEnds[l] < entry.range.start) {
            chosen = l;
            laneEnds[l] = entry.range.end;
            break;
          }
        }
        if (chosen == -1) {
          chosen = laneEnds.length;
          laneEnds.add(entry.range.end);
        }
        assignedLanes.add(chosen);
      }

      final count = laneEnds.length;
      for (int k = 0; k < cluster.length; k++) {
        final e = cluster[k];
        result.add(
          _PlacedItem(
            item: e.item,
            start: e.range.start,
            end: e.range.end,
            lane: assignedLanes[k],
            laneCount: count,
          ),
        );
      }

      i = j;
    }
    return result;
  }

  DateTime? _columnDate(int weekday, List<ScheduleItem> dayItems) {
    final ws = widget.weekStart;
    if (ws != null) {
      final offset = weekday - ws.weekday;
      final d = DateTime(ws.year, ws.month, ws.day + offset);
      return d;
    }
    for (final item in dayItems) {
      final parsed = _parseStudyDate(item.studyDate);
      if (parsed != null) return parsed;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    int maxPeriod = 8;
    final byDay = List.generate(7, (_) => <ScheduleItem>[]);

    for (final item in widget.items) {
      final range = _parsePeriodRange(item);
      if (range.end > maxPeriod) maxPeriod = range.end;
      final wd = _normalizeWeekday(item.dayOfWeek);
      if (wd != null) {
        byDay[wd - 1].add(item);
      }
    }
    maxPeriod = maxPeriod.clamp(8, 16);

    final placedByDay = [
      for (int d = 0; d < 7; d++) _layoutDayItems(byDay[d]),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth - _periodColWidth;
        final dayColWidth = math.max(_minDayColWidth, availableWidth / 7);
        _lastDayColWidth = dayColWidth;
        final gridWidth = dayColWidth * 7;
        final gridHeight = maxPeriod * _periodHeight;

        return Column(
          children: [
            // Hàng tiêu đề cố định phía trên (đồng bộ cuộn ngang với thân bảng)
            SizedBox(
              height: _headerHeight,
              child: Row(
                children: [
                  Container(
                    width: _periodColWidth,
                    height: _headerHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.surface.withValues(alpha: 0.72),
                      border: Border(
                        bottom: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                        right: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                    child: Text(
                      'Tiết',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _headerHController,
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: gridWidth,
                        height: _headerHeight,
                        child: Row(
                          children: [
                            for (int d = 0; d < 7; d++)
                              Builder(
                                builder: (_) {
                                  final weekday = d + 1;
                                  final colDate =
                                      _columnDate(weekday, byDay[d]);
                                  final isTodayCol =
                                      widget.highlightTodayColumn &&
                                          weekday == widget.today.weekday;
                                  return Container(
                                    width: dayColWidth,
                                    height: _headerHeight,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: isTodayCol
                                          ? scheme.primary
                                              .withValues(alpha: 0.16)
                                          : scheme.surface
                                              .withValues(alpha: 0.55),
                                      border: Border(
                                        bottom: BorderSide(
                                          color: isTodayCol
                                              ? scheme.primary
                                              : scheme.outlineVariant
                                                  .withValues(alpha: 0.5),
                                          width: isTodayCol ? 2 : 1,
                                        ),
                                        right: BorderSide(
                                          color: scheme.outlineVariant
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isTodayCol)
                                              Container(
                                                width: 6,
                                                height: 6,
                                                margin: const EdgeInsets.only(
                                                    right: 4),
                                                decoration: BoxDecoration(
                                                  color: scheme.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            Text(
                                              _kShortWeekdays[d],
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                fontWeight: isTodayCol
                                                    ? FontWeight.w800
                                                    : FontWeight.w700,
                                                color: isTodayCol
                                                    ? scheme.primary
                                                    : scheme.onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (colDate != null)
                                          Text(
                                            _formatShortDate(colDate),
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              fontSize: 10.5,
                                              color: isTodayCol
                                                  ? scheme.primary
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Thân bảng cuộn dọc + ngang mượt
            Expanded(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Cột số tiết cố định bên trái
                    SizedBox(
                      width: _periodColWidth,
                      height: gridHeight,
                      child: Column(
                        children: [
                          for (int p = 1; p <= maxPeriod; p++)
                            Container(
                              width: _periodColWidth,
                              height: _periodHeight,
                              alignment: Alignment.topCenter,
                              padding: const EdgeInsets.only(top: 6),
                              decoration: BoxDecoration(
                                color: scheme.surface.withValues(alpha: 0.45),
                                border: Border(
                                  bottom: BorderSide(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.3),
                                  ),
                                  right: BorderSide(
                                    color: scheme.outlineVariant
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                              child: Text(
                                '$p',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Lưới 7 ngày
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _bodyHController,
                        scrollDirection: Axis.horizontal,
                        child: RepaintBoundary(
                          child: SizedBox(
                            width: gridWidth,
                            height: gridHeight,
                            child: Stack(
                              children: [
                                // Nền cột (tô nhấn cột hôm nay) + đường kẻ ngang/dọc
                                for (int d = 0; d < 7; d++)
                                  Positioned(
                                    left: d * dayColWidth,
                                    top: 0,
                                    width: dayColWidth,
                                    height: gridHeight,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: (widget.highlightTodayColumn &&
                                                d + 1 == widget.today.weekday)
                                            ? scheme.primary
                                                .withValues(alpha: 0.06)
                                            : Colors.transparent,
                                        border: Border(
                                          right: BorderSide(
                                            color: scheme.outlineVariant
                                                .withValues(alpha: 0.25),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                for (int p = 1; p <= maxPeriod; p++)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: (p - 1) * _periodHeight,
                                    height: _periodHeight,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: scheme.outlineVariant
                                                .withValues(alpha: 0.28),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                // Các ô môn học
                                for (int d = 0; d < 7; d++)
                                  for (final placed in placedByDay[d])
                                    _buildCourseBlock(
                                      context: context,
                                      placed: placed,
                                      dayIndex: d,
                                      dayColWidth: dayColWidth,
                                      isDark: isDark,
                                    ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCourseBlock({
    required BuildContext context,
    required _PlacedItem placed,
    required int dayIndex,
    required double dayColWidth,
    required bool isDark,
  }) {
    final item = placed.item;
    final duration = (placed.end - placed.start + 1).clamp(1, 16);
    final slotWidth = dayColWidth / placed.laneCount;
    final left = (dayIndex * dayColWidth) + (placed.lane * slotWidth) + 2;
    final width = math.max(24.0, slotWidth - 4);
    final top = ((placed.start - 1) * _periodHeight) + 2;
    final height = math.max(28.0, (duration * _periodHeight) - 4);

    final colorKey =
        item.subjectCode.isNotEmpty ? item.subjectCode : item.subjectName;
    final bgColor = _subjectHueColor(colorKey, isDark: isDark, accent: false);
    final accentColor =
        _subjectHueColor(colorKey, isDark: isDark, accent: true);
    final textColor =
        isDark ? Colors.white.withValues(alpha: 0.94) : const Color(0xFF152033);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: RepaintBoundary(
        child: Material(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.onTapItem(item),
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 4, 4, 4),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: accentColor, width: 3.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Text(
                      item.subjectName,
                      maxLines: duration >= 3 ? 3 : (duration == 2 ? 2 : 1),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                  if (item.room.isNotEmpty && duration >= 2) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.room,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w600,
                        color: accentColor,
                      ),
                    ),
                  ],
                  if (item.resolvedTimeRange.isNotEmpty && duration >= 3) ...[
                    const SizedBox(height: 1),
                    Text(
                      item.resolvedTimeRange,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        color: textColor.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'Chưa cập nhật' : value,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 100),
      children: [
        Icon(Icons.error_outline, size: 48, color: scheme.error),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ),
      ],
    );
  }
}
