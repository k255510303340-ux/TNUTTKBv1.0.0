// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class TodayScheduleBanner extends StatelessWidget {
  const TodayScheduleBanner({
    super.key,
    required this.isViewingToday,
    required this.onJumpToToday,
    this.classCountToday,
    this.date,
  });

  final bool isViewingToday;
  final VoidCallback onJumpToToday;
  final int? classCountToday;
  final DateTime? date;

  static const List<String> _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];

  static String formatVietnameseDate(DateTime d) {
    final wd = _weekdays[d.weekday - 1];
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$wd, $day/$month/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final now = date ?? DateTime.now();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateLabel = formatVietnameseDate(now);
    final subtitle = classCountToday == null
        ? dateLabel
        : classCountToday == 0
            ? '$dateLabel • Không có lịch học'
            : '$dateLabel • $classCountToday buổi học';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isViewingToday
            ? scheme.primary.withValues(alpha: 0.14)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isViewingToday
              ? scheme.primary.withValues(alpha: 0.45)
              : scheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              now.day.toString(),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Hôm nay',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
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
              icon: const Icon(Icons.today_rounded, size: 18),
              label: const Text('Về hôm nay'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Đang xem',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
