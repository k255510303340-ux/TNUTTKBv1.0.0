import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';
import 'package:tnut_student_app/features/auth/data/auth_repository.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/main.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(SecureStorage storage)
      : super(client: TnutApiClient(storage: storage), storage: storage);

  @override
  Future<TnutUser?> restoreSession() async => null;

  @override
  Future<({String studentId, String password, bool rememberMe})>
      loadSavedCredentials() async {
    return (studentId: '', password: '', rememberMe: false);
  }
}

void main() {
  testWidgets('Hien thi man hinh dang nhap TNUT', (tester) async {
    final storage = SecureStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider
              .overrideWithValue(_FakeAuthRepository(storage)),
        ],
        child: const TnutStudentApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cổng Sinh Viên TNUT'), findsOneWidget);
  });
}
