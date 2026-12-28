// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tnut_student_app/core/config/tnut_config.dart';
import 'package:tnut_student_app/core/notifications/schedule_reminder_service.dart';
import 'package:tnut_student_app/core/ota_update_service.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/auth/presentation/login_screen.dart';
import 'package:tnut_student_app/features/portal/presentation/home_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
const String _kThemeModeKey = 'app_theme_mode';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await ScheduleReminderService.instance.init();
  } catch (e, st) {
    debugPrint('Init notifications error: $e\n$st');
  }
  // Đọc trạng thái Sáng/Tối đã lưu trước khi dựng giao diện (tránh nháy sáng)
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString(_kThemeModeKey);

  final overrides = <Override>[];
  if (savedTheme != null) {
    final mode = ThemeMode.values.firstWhere(
      (m) => m.name == savedTheme,
      orElse: () => ThemeMode.system,
    );
    overrides.add(glassThemeModeProvider.overrideWith((ref) => mode));
  }

  runApp(
    ProviderScope(
      overrides: overrides,
      child: const TnutStudentApp(),
    ),
  );
}

class TnutStudentApp extends ConsumerStatefulWidget {
  const TnutStudentApp({super.key});

  @override
  ConsumerState<TnutStudentApp> createState() => _TnutStudentAppState();
}

class _TnutStudentAppState extends ConsumerState<TnutStudentApp> {
  @override
  void initState() {
    super.initState();
    // Tự kiểm tra bản cập nhật mới từ GitHub Releases ngay khi mở app
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = navigatorKey.currentState?.overlay?.context ??
          navigatorKey.currentContext;
      if (ctx != null) {
        OtaUpdateService.checkForUpdate(ctx);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Lưu vào máy mỗi khi nút gạt ở portal_hub_tab đổi Sáng/Tối
    ref.listen<ThemeMode>(glassThemeModeProvider, (previous, next) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kThemeModeKey, next.name);
    });

    final auth = ref.watch(authControllerProvider);
    final themeMode = ref.watch(glassThemeModeProvider);
    final activeSchool =
        ref.watch(multiSchoolProvider).activeSchool ?? SchoolRegistry.tnut;

    Widget screen;
    if (!auth.initialized) {
      screen = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (auth.user != null) {
      screen = const HomeScreen();
    } else {
      screen = const LoginScreen();
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: TnutConfig.portalName,
      debugShowCheckedModeBanner: false,
      theme: buildLiquidGlassTheme(
        isDark: false,
        seedColor: activeSchool.accentColor,
      ),
      darkTheme: buildLiquidGlassTheme(
        isDark: true,
        seedColor: activeSchool.accentColor,
      ),
      themeMode: themeMode,
      home: screen,
    );
  }
}
