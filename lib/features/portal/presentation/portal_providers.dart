import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/data/extended_portal_repository.dart';
import 'package:tnut_student_app/features/portal/data/native_phase1_repository.dart';
import 'package:tnut_student_app/features/portal/data/native_phase2_repository.dart';
import 'package:tnut_student_app/features/portal/data/native_phase3_repository.dart';
import 'package:tnut_student_app/features/portal/data/tnut_portal_repository.dart';
import 'package:tnut_student_app/features/portal/domain/extended_portal_models.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase1_models.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase2_models.dart';
import 'package:tnut_student_app/features/portal/domain/native_phase3_models.dart';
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

final nativePhase1RepositoryProvider = Provider<NativePhase1Repository>(
  (ref) => NativePhase1Repository(
    dio: ref.watch(tnutApiClientProvider).dio,
  ),
);

final nativePhase2RepositoryProvider = Provider<NativePhase2Repository>(
  (ref) => NativePhase2Repository(
    dio: ref.watch(tnutApiClientProvider).dio,
  ),
);

final nativePhase3RepositoryProvider = Provider<NativePhase3Repository>(
  (ref) => NativePhase3Repository(
    dio: ref.watch(tnutApiClientProvider).dio,
  ),
);
final isDemoSessionProvider = Provider<bool>(
  (ref) => ref.watch(
    authControllerProvider.select((s) => s.user?.isDemo ?? false),
  ),
);

/// Đổi mỗi khi đăng nhập, đăng xuất hoặc đổi tài khoản/token để tự động làm mới toàn bộ dữ liệu.
final sessionKeyProvider = Provider<String>(
  (ref) => ref.watch(
    authControllerProvider.select((s) {
      final u = s.user;
      if (u == null) return '';
      return '${u.studentId}|${u.accessToken}|${u.isDemo}';
    }),
  ),
);

final semestersProvider = FutureProvider<List<SemesterOption>>((ref) {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<List<SemesterOption>>().future;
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
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<List<ScheduleItem>>().future;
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
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<List<ExamItem>>().future;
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
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<List<TuitionItem>>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  return ref.watch(portalRepositoryProvider).fetchTuitions(isDemo: isDemo);
});

final gradesProvider = FutureProvider<List<GradeItem>>((ref) {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<List<GradeItem>>().future;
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
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<GradeOverview>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  return ref.watch(portalRepositoryProvider).fetchGradeOverview(isDemo: isDemo);
});

final eduBillProvider = FutureProvider<EduBillSummary?>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return null;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  if (isDemo || school.endpoints.pathForModule('receipts').trim().isEmpty) {
    return null;
  }
  return ref.watch(extendedPortalRepositoryProvider).fetchEduBill(school);
});

final unreadNoticeCountProvider = FutureProvider<int>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return 0;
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

// --- Đợt Native 1 ---

final semesterScheduleProvider =
    FutureProvider.family<SemesterScheduleResponse, String>(
  (ref, semesterCode) async {
    final sessionKey = ref.watch(sessionKeyProvider);
    if (sessionKey.isEmpty) {
      return Completer<SemesterScheduleResponse>().future;
    }
    final isDemo = ref.watch(isDemoSessionProvider);
    final school = ref.watch(activeSchoolProvider);
    return ref.watch(nativePhase1RepositoryProvider).fetchSemesterSchedule(
          school,
          semesterCode: semesterCode,
          isDemo: isDemo,
        );
  },
);

final prerequisiteBundlesProvider =
    FutureProvider<List<PrerequisiteTabBundle>>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) {
    return Completer<List<PrerequisiteTabBundle>>().future;
  }
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref
      .watch(nativePhase1RepositoryProvider)
      .fetchPrerequisiteBundles(school, isDemo: isDemo);
});

final graduationReviewProvider =
    FutureProvider<GraduationReviewResponse>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) {
    return Completer<GraduationReviewResponse>().future;
  }
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref
      .watch(nativePhase1RepositoryProvider)
      .fetchGraduationReview(school, isDemo: isDemo);
});

// --- Đợt Native 2 ---

final feedbackBundleProvider = FutureProvider<FeedbackBundle>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<FeedbackBundle>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref
      .watch(nativePhase2RepositoryProvider)
      .fetchFeedbackBundle(school, isDemo: isDemo);
});

final wishlistBundleProvider = FutureProvider<WishlistBundle>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<WishlistBundle>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref
      .watch(nativePhase2RepositoryProvider)
      .fetchWishlistBundle(school, isDemo: isDemo);
});

final withdrawalBundleProvider = FutureProvider<WithdrawalBundle>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<WithdrawalBundle>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref
      .watch(nativePhase2RepositoryProvider)
      .fetchWithdrawalBundle(school, isDemo: isDemo);
});

final certificateBundleProvider = FutureProvider.family<
    CertificateBundle, ({int loaiGcn, bool allSemesters})>((ref, query) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<CertificateBundle>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  return ref.watch(nativePhase3RepositoryProvider).fetchCertificateBundle(
        school,
        loaiGcn: query.loaiGcn,
        allSemesters: query.allSemesters,
        isDemo: isDemo,
      );
});

final dormBundleProvider = FutureProvider<DormBundle>((ref) async {
  final sessionKey = ref.watch(sessionKeyProvider);
  if (sessionKey.isEmpty) return Completer<DormBundle>().future;
  final isDemo = ref.watch(isDemoSessionProvider);
  final school = ref.watch(activeSchoolProvider);
  final studentId = ref.watch(
    authControllerProvider.select((s) => s.user?.studentId ?? ''),
  );
  return ref.watch(nativePhase3RepositoryProvider).fetchDormBundle(
        school,
        studentId: studentId,
        isDemo: isDemo,
      );
});
