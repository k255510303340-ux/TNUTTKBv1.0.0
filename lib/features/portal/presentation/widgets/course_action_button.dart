// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/features/portal/presentation/course_registration_controller.dart';

class CourseActionButton extends ConsumerWidget {
  final UniversityProfile school;
  final String groupId;
  final String courseCode;
  final String courseName;
  final String groupCode;
  final bool isRegistered;
  final Future<void> Function() onRefreshLists;
  final Map<String, dynamic>? extraFilter;

  const CourseActionButton({
    super.key,
    required this.school,
    required this.groupId,
    required this.courseCode,
    required this.courseName,
    required this.groupCode,
    required this.isRegistered,
    required this.onRefreshLists,
    this.extraFilter,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regState = ref.watch(courseRegistrationControllerProvider);
    final isBusy = regState.processingIds.contains(groupId);

    return FilledButton.tonalIcon(
      onPressed: isBusy
          ? null
          : () async {
              if (isRegistered) {
                final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Xác nhận hủy học phần'),
                        content: Text('Hủy lớp $courseName ($groupCode)?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Giữ lại'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Hủy học phần'),
                          ),
                        ],
                      ),
                    ) ??
                    false;
                if (!confirmed) return;
              }

              final result = await ref
                  .read(courseRegistrationControllerProvider.notifier)
                  .submit(
                    school: school,
                    classGroupId: groupId,
                    courseCode: courseCode,
                    isCancel: isRegistered,
                    onRefreshLists: onRefreshLists,
                    extraFilter: extraFilter,
                  );

              if (!context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(result.message),
                    backgroundColor: result.success
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                );
            },
      icon: isBusy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              isRegistered
                  ? Icons.remove_circle_outline_rounded
                  : Icons.add_circle_outline_rounded,
            ),
      label: Text(
        isBusy
            ? (isRegistered ? 'Đang hủy...' : 'Đang đăng ký...')
            : (isRegistered ? 'Hủy học phần' : 'Đăng ký'),
      ),
    );
  }
}
