import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/data/portal_enrollment_api.dart';
import 'package:tnut_student_app/features/portal/domain/portal_enroll_result.dart';

class CourseRegistrationState {
  final Set<String> processingIds;
  final String? lastBannerMessage;
  final bool? lastBannerSuccess;

  const CourseRegistrationState({
    this.processingIds = const {},
    this.lastBannerMessage,
    this.lastBannerSuccess,
  });

  CourseRegistrationState copyWith({
    Set<String>? processingIds,
    String? lastBannerMessage,
    bool? lastBannerSuccess,
    bool clearBanner = false,
  }) {
    return CourseRegistrationState(
      processingIds: processingIds ?? this.processingIds,
      lastBannerMessage:
          clearBanner ? null : (lastBannerMessage ?? this.lastBannerMessage),
      lastBannerSuccess:
          clearBanner ? null : (lastBannerSuccess ?? this.lastBannerSuccess),
    );
  }
}

class CourseRegistrationController extends Notifier<CourseRegistrationState> {
  @override
  CourseRegistrationState build() => const CourseRegistrationState();

  Future<PortalEnrollResult> submit({
    required UniversityProfile school,
    required String classGroupId,
    required String courseCode,
    required bool isCancel,
    required Future<void> Function() onRefreshLists,
    Map<String, dynamic>? extraFilter,
  }) async {
    if (state.processingIds.contains(classGroupId)) {
      return const PortalEnrollResult(
        success: false,
        message: 'Đang xử lý yêu cầu trước đó...',
      );
    }

    state = state.copyWith(
      processingIds: {...state.processingIds, classGroupId},
      clearBanner: true,
    );

    try {
      final api = PortalEnrollmentApi(
        client: ref.read(tnutApiClientProvider),
      );
      final result = await api.enrollOrCancelCourse(
        school,
        classGroupId: classGroupId,
        courseCode: courseCode,
        isCancel: isCancel,
        extraFilter: extraFilter,
      );

      if (result.success) {
        await onRefreshLists();
      }

      state = state.copyWith(
        lastBannerMessage: result.message,
        lastBannerSuccess: result.success,
      );
      return result;
    } on TnutException catch (e) {
      state = state.copyWith(
        lastBannerMessage: e.message,
        lastBannerSuccess: false,
      );
      return PortalEnrollResult(success: false, message: e.message);
    } finally {
      final next = {...state.processingIds}..remove(classGroupId);
      state = state.copyWith(processingIds: next);
    }
  }
}

final courseRegistrationControllerProvider =
    NotifierProvider<CourseRegistrationController, CourseRegistrationState>(
  CourseRegistrationController.new,
);
