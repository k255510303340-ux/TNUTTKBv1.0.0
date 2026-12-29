// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/portal_webview_page.dart';
import 'package:tnut_student_app/features/portal/webview/portal_session_storage_builder.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/training_activity_page.dart';

class PortalQuickLauncher {
  PortalQuickLauncher._();

  /// Mở thẳng Hoạt động rèn luyện sinh viên (SSO Cách 1: xin ticket mới -> mở drl.tnut.edu.vn/sso).
  static Future<void> openTrainingActivity({
    required BuildContext context,
    required WidgetRef ref,
    required UniversityProfile school,
    Color? accentColor,
  }) async {
    final user = ref.read(authControllerProvider).user;
    if (user?.isDemo == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chế độ dùng thử chưa hỗ trợ đăng nhập SSO Hoạt động rèn luyện.',
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrainingActivityPage(
          portalBaseUrl: school.normalizedBaseUrl,
          studentId: user?.studentId ?? '',
          accentColor: accentColor ?? school.accentColor,
        ),
      ),
    );
  }

  /// Mở cổng trường (hoặc 1 hash route cụ thể) với phiên CURRENT_USER bơm vào sessionStorage + auto-fill dự phòng.
  static Future<void> openPortalRoute({
    required BuildContext context,
    required WidgetRef ref,
    required UniversityProfile school,
    required String title,
    String? initialUrl,
    String? targetRoute,
    Color? accentColor,
    bool autoLogin = true,
    bool showLoadingOverlay = true,
  }) async {
    final user = ref.read(authControllerProvider).user;
    final schoolCode = school.id == 'tnut' ? 'CNTN' : '';
    final entryUrl = (initialUrl != null && initialUrl.trim().isNotEmpty)
        ? initialUrl.trim()
        : school.normalizedBaseUrl;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PortalWebViewPage(
          title: title,
          initialUrl: entryUrl,
          targetRoute: targetRoute,
          accentColor: accentColor ?? school.accentColor,
          autoLogin: autoLogin,
          interceptNewWindow: true,
          showLoadingOverlay: showLoadingOverlay,
          sessionStorageBuilder: (accessToken) =>
              PortalSessionStorageBuilder.buildSessionStorage(
            accessToken: accessToken,
            studentId: user?.studentId ?? '',
            fullName: user?.fullName ?? '',
            schoolCode: schoolCode,
          ),
        ),
      ),
    );
  }
}
