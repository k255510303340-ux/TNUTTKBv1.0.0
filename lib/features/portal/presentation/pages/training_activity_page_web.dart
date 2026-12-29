// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/webview/training_activity_sso_service.dart';
import 'package:url_launcher/url_launcher.dart';

class TrainingActivityPage extends ConsumerStatefulWidget {
  final String title;
  final String portalBaseUrl;
  final String studentId;
  final Color accentColor;
  final String generateTicketPath;
  final String ssoEntryUrl;
  final String redirectParam;

  const TrainingActivityPage({
    super.key,
    this.title = 'Hoạt động rèn luyện sinh viên',
    required this.portalBaseUrl,
    required this.studentId,
    this.accentColor = const Color(0xFF2563EB),
    this.generateTicketPath =
        TrainingActivitySsoService.defaultGenerateTicketPath,
    this.ssoEntryUrl = TrainingActivitySsoService.defaultSsoEntryUrl,
    this.redirectParam = TrainingActivitySsoService.defaultRedirectParam,
  });

  @override
  ConsumerState<TrainingActivityPage> createState() =>
      _TrainingActivityPageState();
}

class _TrainingActivityPageState extends ConsumerState<TrainingActivityPage> {
  bool _loading = true;
  String? _targetUrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _resolveAndOpen();
  }

  Future<void> _resolveAndOpen() async {
    setState(() {
      _loading = true;
      _errorText = null;
    });
    try {
      final dio = ref.read(tnutApiClientProvider).dio;
      final target = await TrainingActivitySsoService(dio)
          .fetchTrainingActivityTarget(
        portalBaseUrl: widget.portalBaseUrl,
        generateTicketPath: widget.generateTicketPath,
        ssoEntryUrl: widget.ssoEntryUrl,
        redirectParam: widget.redirectParam,
      );
      if (!mounted) return;
      setState(() {
        _targetUrl = target.url ?? target.baseUrl;
        _loading = false;
      });
      final uri = Uri.tryParse(_targetUrl ?? '');
      if (uri != null && uri.hasScheme) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: LiquidGlassBackground(
        accentColor: widget.accentColor,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: LiquidGlassCard(
                  borderRadius: 999,
                  blur: 12,
                  enableBlur: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Đóng',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: LiquidGlassCard(
                      borderRadius: 24,
                      child: _loading
                          ? const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 12),
                                Text('Đang tạo phiên điểm rèn luyện...'),
                              ],
                            )
                          : _errorText != null
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 40,
                                      color: scheme.error,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      _errorText!,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: _resolveAndOpen,
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Thử lại'),
                                    ),
                                  ],
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Đã tạo phiên đăng nhập Hoạt động rèn luyện.',
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    LiquidGlassButton(
                                      label: 'Mở trang rèn luyện',
                                      icon: Icons.open_in_new_rounded,
                                      color: widget.accentColor,
                                      onPressed: () {
                                        final uri =
                                            Uri.tryParse(_targetUrl ?? '');
                                        if (uri != null) {
                                          launchUrl(
                                            uri,
                                            mode: LaunchMode.externalApplication,
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}