import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/network/tnut_api_client.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/storage/secure_storage.dart';
import 'package:tnut_student_app/features/auth/data/auth_repository.dart';

final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage());

/// Khóa single-flight giúp nhiều API cùng báo 401/expired chỉ đăng nhập lại 1 lần,
/// đồng thời chặn vòng lặp spam server hoặc ghi đè sau khi người dùng vừa đăng xuất.
class _ReLoginGuard {
  Future<bool>? _inFlight;
  DateTime? _lastFailureAt;
  int _epoch = 0;

  static const Duration _failureCooldown = Duration(seconds: 3);

  int get epoch => _epoch;

  void reset() {
    _epoch++;
    _lastFailureAt = null;
  }

  Future<bool> run(Future<bool> Function(int myEpoch) action) {
    final active = _inFlight;
    if (active != null) return active;

    final lastFail = _lastFailureAt;
    if (lastFail != null &&
        DateTime.now().difference(lastFail) < _failureCooldown) {
      return Future<bool>.value(false);
    }

    final myEpoch = _epoch;
    final future = () async {
      try {
        final ok = await action(myEpoch);
        if (myEpoch == _epoch) {
          _lastFailureAt = ok ? null : DateTime.now();
        }
        return ok;
      } catch (_) {
        if (myEpoch == _epoch) {
          _lastFailureAt = DateTime.now();
        }
        return false;
      } finally {
        _inFlight = null;
      }
    }();

    _inFlight = future;
    return future;
  }
}

final _reLoginGuardProvider = Provider<_ReLoginGuard>((ref) => _ReLoginGuard());

final Provider<TnutApiClient> tnutApiClientProvider =
    Provider<TnutApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final guard = ref.watch(_reLoginGuardProvider);

  final client = TnutApiClient(
    storage: storage,
    baseUrlProvider: () =>
        (ref.read(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut)
            .normalizedBaseUrl,
  );

  client.onSessionExpiredReLogin = () {
    return guard.run((myEpoch) async {
      final isDemo = (await storage.read(StorageKeys.isDemoMode)) == 'true';
      if (isDemo) return false;

      // Ưu tiên savedUsername, fallback studentId cho phiên cũ đã lưu trước bản sửa này
      final savedUser =
          (await storage.read(StorageKeys.savedUsername))?.trim() ?? '';
      final username = savedUser.isNotEmpty
          ? savedUser
          : ((await storage.read(StorageKeys.studentId))?.trim() ?? '');
      final password = await storage.read(StorageKeys.savedPassword) ?? '';
      if (username.isEmpty || password.isEmpty) return false;

      final activeSchool =
          ref.read(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;
      client.updateBaseUrl(activeSchool.normalizedBaseUrl);

      final user = await ref.read(authRepositoryProvider).login(
            studentId: username,
            password: password,
            rememberMe: true,
            demoMode: false,
          );

      // Nếu người dùng bấm Đăng xuất trong lúc đang tự đăng nhập lại -> hủy phiên mới
      if (guard.epoch != myEpoch) {
        await ref.read(authRepositoryProvider).logout();
        return false;
      }

      final stillSaved =
          (await storage.read(StorageKeys.savedPassword) ?? '').isNotEmpty;
      if (!stillSaved) {
        await ref.read(authRepositoryProvider).logout();
        return false;
      }

      ref.read(authControllerProvider.notifier).setRestoredUser(user);
      return true;
    });
  };

  return client;
});

final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>(
  (ref) => AuthRepository(
    client: ref.watch(tnutApiClientProvider),
    storage: ref.watch(secureStorageProvider),
  ),
);

class AuthState {
  final bool initialized;
  final bool loading;
  final TnutUser? user;
  final String? error;

  const AuthState({
    this.initialized = false,
    this.loading = false,
    this.user,
    this.error,
  });

  AuthState copyWith({
    bool? initialized,
    bool? loading,
    TnutUser? user,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      initialized: initialized ?? this.initialized,
      loading: loading ?? this.loading,
      user: user ?? this.user,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  bool _disposed = false;

  @override
  AuthState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_restore);
    return const AuthState();
  }

  Future<void> _restore() async {
    try {
      final saved = await ref.read(authRepositoryProvider).restoreSession();
      if (_disposed) return;
      state = AuthState(initialized: true, user: saved);
    } catch (_) {
      if (_disposed) return;
      state = const AuthState(initialized: true);
    }
  }

  void setRestoredUser(TnutUser user) {
    if (_disposed) return;
    if (state.initialized && state.user == user) return;
    state = AuthState(initialized: true, user: user);
  }

  Future<void> login({
    required String studentId,
    required String password,
    required bool rememberMe,
    required bool demoMode,
  }) async {
    ref.read(_reLoginGuardProvider).reset();
    state = state.copyWith(loading: true, clearError: true);
    try {
      final activeSchool =
          ref.read(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;
      ref
          .read(tnutApiClientProvider)
          .updateBaseUrl(activeSchool.normalizedBaseUrl);

      final user = await ref.read(authRepositoryProvider).login(
            studentId: studentId,
            password: password,
            rememberMe: rememberMe,
            demoMode: demoMode,
          );
      if (_disposed) return;
      state = AuthState(initialized: true, user: user);
    } on TnutException catch (e) {
      if (_disposed) return;
      state = state.copyWith(loading: false, error: e.message);
    } catch (e) {
      if (_disposed) return;
      state = state.copyWith(loading: false, error: 'Lỗi đăng nhập: $e');
    }
  }

  void clearError() {
    if (state.error != null) state = state.copyWith(clearError: true);
  }

  Future<void> logout() async {
    ref.read(_reLoginGuardProvider).reset();
    await ref.read(authRepositoryProvider).logout();
    final storage = ref.read(secureStorageProvider);
    await storage.delete(StorageKeys.savedUsername);
    await storage.delete(StorageKeys.savedPassword);
    if (_disposed) return;
    state = const AuthState(initialized: true);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
