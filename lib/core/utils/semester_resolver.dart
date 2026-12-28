class SemesterResolver {
  SemesterResolver._();

  /// Chọn học kỳ mặc định là kỳ hiện tại theo thứ tự ưu tiên:
  /// 1. Cờ `isCurrent` từ server (nếu có)
  /// 2. Ngày hôm nay nằm trong [startDate, endDate]
  /// 3. Kỳ đã bắt đầu gần nhất (startDate <= hôm nay)
  /// 4. Kỳ sắp tới gần nhất (nếu tất cả đều chưa bắt đầu)
  /// 5. Mã học kỳ mới nhất (VD: 20261 > 20252, HK1 2026-2027 > HK2 2025-2026)
  static T? pickCurrentSemester<T>(
    List<T> semesters, {
    DateTime? now,
    bool Function(T item)? isCurrent,
    DateTime? Function(T item)? startDate,
    DateTime? Function(T item)? endDate,
    String Function(T item)? codeOf,
  }) {
    if (semesters.isEmpty) return null;
    final rawNow = now ?? DateTime.now();
    final today = DateTime(rawNow.year, rawNow.month, rawNow.day);

    // 1. Theo cờ do server trả về
    if (isCurrent != null) {
      for (final item in semesters) {
        if (isCurrent(item)) return item;
      }
    }

    // 2. Theo khoảng ngày bắt đầu - kết thúc
    if (startDate != null && endDate != null) {
      for (final item in semesters) {
        final s = startDate(item);
        final e = endDate(item);
        if (s != null && e != null) {
          final sd = DateTime(s.year, s.month, s.day);
          final ed = DateTime(e.year, e.month, e.day);
          if (!today.isBefore(sd) && !today.isAfter(ed)) {
            return item;
          }
        }
      }
    }

    // 3 & 4. Theo ngày bắt đầu gần nhất
    if (startDate != null) {
      T? latestStarted;
      DateTime? latestStartedDate;
      T? earliestUpcoming;
      DateTime? earliestUpcomingDate;

      for (final item in semesters) {
        final s = startDate(item);
        if (s == null) continue;
        final sd = DateTime(s.year, s.month, s.day);
        if (!sd.isAfter(today)) {
          if (latestStartedDate == null || sd.isAfter(latestStartedDate)) {
            latestStartedDate = sd;
            latestStarted = item;
          }
        } else {
          if (earliestUpcomingDate == null ||
              sd.isBefore(earliestUpcomingDate)) {
            earliestUpcomingDate = sd;
            earliestUpcoming = item;
          }
        }
      }
      if (latestStarted != null) return latestStarted;
      if (earliestUpcoming != null) return earliestUpcoming;
    }

    // 5. Fallback theo mã/tên học kỳ
    if (codeOf != null) {
      T? best;
      int? bestScore;
      for (final item in semesters) {
        final score = _scoreSemesterCode(codeOf(item));
        if (score != null && (bestScore == null || score > bestScore)) {
          bestScore = score;
          best = item;
        }
      }
      if (best != null) return best;
    }

    return semesters.first;
  }

  static int? _scoreSemesterCode(String raw) {
    final text = raw.trim().toLowerCase();

    // Dạng "HK1 2026-2027" hoặc "Học kỳ 2 2025-2026"
    final hkFirst = RegExp(
      r'(?:hk|học kỳ|hoc ky|kỳ|ky)\s*([1-3])\D*(20\d{2})',
    ).firstMatch(text);
    if (hkFirst != null) {
      final term = int.parse(hkFirst.group(1)!);
      final year = int.parse(hkFirst.group(2)!);
      return year * 10 + term;
    }

    // Dạng "2025-2026-2", "2025-26 HK2"
    final rangeFirst = RegExp(
      r'(20\d{2})\s*[-_/]\s*(?:20)?\d{2}\D*([1-3])',
    ).firstMatch(text);
    if (rangeFirst != null) {
      final year = int.parse(rangeFirst.group(1)!);
      final term = int.parse(rangeFirst.group(2)!);
      return year * 10 + term;
    }

    // Dạng gọn "20261", "2026_2"
    final compact =
        RegExp(r'(20\d{2})\s*[-_/]?\s*([1-3])(?:\D|$)').firstMatch(text);
    if (compact != null) {
      final year = int.parse(compact.group(1)!);
      final term = int.parse(compact.group(2)!);
      return year * 10 + term;
    }

    return null;
  }
}
