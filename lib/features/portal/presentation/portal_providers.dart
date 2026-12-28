import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/data/extended_portal_repository.dart';
import 'package:tnut_student_app/features/portal/data/tnut_portal_repository.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/features/portal/domain/tnut_models.dart';

final activeSchoolProvider = Provider<UniversityProfile>(
  (ref) => ref.watch(
    multiSchoolProvider.select((s) => s.activeSchool ?? SchoolRegistry.tnut),
  ),
);

final portalRepositoryProvider = Provider<TnutPortalRepository>(
  (ref) => TnutPortalRepository(ref.watch(tnutApiClientProvider)),
);

final extendedPortalRepositoryProvider = Provider<ExtendedPortalRepository>(
  (ref) => ExtendedPortalRepository(
    dio: ref.watch(tnutApiClientProvider).dio,
  ),
);

final isDemoSessionProvider = Provider<bool>(
  (ref) => ref.watch(
    authControllerProvider.select((s) => s.user?.isDemo ?? false),
  ),
);

final semestersProvider = FutureProvider<List<SemesterOption>>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  ref.watch(activeSchoolProvider.select((s) => s.normalizedBaseUrl));
  return ref.watch(portalRepositoryProvider).fetchSemesters(isDemo: isDemo);
});

final selectedSemesterProvider = StateProvider<String?>((ref) => null);
final selectedDayProvider = StateProvider<String>((ref) => 'Tất cả');

/// Tự động chọn học kỳ hiện hành theo API cổng trường (trừ khi người dùng tự đổi).
final effectiveSemesterProvider = Provider<AsyncValue<String?>>((ref) {
  final semestersAsync = ref.watch(semestersProvider);
  final picked = ref.watch(selectedSemesterProvider);

  return semestersAsync.whenData((list) {
    if (list.isEmpty) return null;
    if (picked != null &&
        picked.isNotEmpty &&
        list.any((s) => s.code == picked)) {
      return picked;
    }
    return resolveDefaultSemesterCode(list);
  });
});

final schedulesProvider = FutureProvider<List<ScheduleItem>>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  final semesterState = ref.watch(effectiveSemesterProvider);
  if (!semesterState.hasValue && semesterState.isLoading) {
    return Completer<List<ScheduleItem>>().future;
  }
  return ref
      .watch(portalRepositoryProvider)
      .fetchSchedules(semesterCode: semesterState.value, isDemo: isDemo);
});

final examsProvider = FutureProvider<List<ExamItem>>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  final semesterState = ref.watch(effectiveSemesterProvider);
  if (!semesterState.hasValue && semesterState.isLoading) {
    return Completer<List<ExamItem>>().future;
  }
  return ref
      .watch(portalRepositoryProvider)
      .fetchExams(semesterCode: semesterState.value, isDemo: isDemo);
});

final tuitionsProvider = FutureProvider<List<TuitionItem>>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  return ref.watch(portalRepositoryProvider).fetchTuitions(isDemo: isDemo);
});

final gradesProvider = FutureProvider<List<GradeItem>>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  final semesterState = ref.watch(effectiveSemesterProvider);
  if (!semesterState.hasValue && semesterState.isLoading) {
    return Completer<List<GradeItem>>().future;
  }
  return ref
      .watch(portalRepositoryProvider)
      .fetchGrades(semesterCode: semesterState.value, isDemo: isDemo);
});

final gradeOverviewProvider = FutureProvider<GradeOverview>((ref) {
  final isDemo = ref.watch(isDemoSessionProvider);
  return ref.watch(portalRepositoryProvider).fetchGradeOverview(isDemo: isDemo);
});

final eduBillProvider = FutureProvider<EduBillSummary?>((ref) async {
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  if (isDemo || school.endpoints.pathForModule('receipts').trim().isEmpty) {
    return null;
  }
  return ref.watch(extendedPortalRepositoryProvider).fetchEduBill(school);
});

final unreadNoticeCountProvider = FutureProvider<int>((ref) async {
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  if (isDemo || school.endpoints.pathForModule('news').trim().isEmpty) {
    return 0;
  }
  try {
    final feed = await ref
        .watch(extendedPortalRepositoryProvider)
        .fetchNotices(school, page: 1, limit: 10, includePublic: false);
    return feed.unreadCount;
  } catch (_) {
    return 0;
  }
});
