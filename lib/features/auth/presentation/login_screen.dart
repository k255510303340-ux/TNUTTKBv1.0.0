// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tnut_student_app/core/schools/university_profile.dart';
import 'package:tnut_student_app/core/theme/liquid_glass.dart';
import 'package:tnut_student_app/features/auth/presentation/auth_controller.dart';
import 'package:tnut_student_app/features/portal/presentation/pages/portal_webview_page.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mssvCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _rememberMe = true;
  bool _demoMode = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final saved = await ref.read(authRepositoryProvider).loadSavedCredentials();
    if (!mounted) return;
    setState(() {
      _rememberMe = saved.rememberMe;
      if (saved.studentId.isNotEmpty) _mssvCtrl.text = saved.studentId;
      if (saved.password.isNotEmpty) _passCtrl.text = saved.password;
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    ref.read(authControllerProvider.notifier).login(
          studentId: _mssvCtrl.text.trim(),
          password: _passCtrl.text,
          rememberMe: _rememberMe,
          demoMode: _demoMode,
        );
  }

  void _openWebPortalOnly(UniversityProfile school) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PortalWebViewPage(
          title: 'Cổng SV ${school.shortName}',
          initialUrl: school.normalizedBaseUrl,
          accentColor: school.accentColor,
        ),
      ),
    );
  }

  Future<void> _openSchoolPickerSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Consumer(
          builder: (ctx, sheetRef, _) {
            final multi = sheetRef.watch(multiSchoolProvider);
            final active = multi.activeSchool ?? SchoolRegistry.tnut;
            final scheme = Theme.of(ctx).colorScheme;

            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                ),
                child: LiquidGlassCard(
                  borderRadius: 28,
                  blur: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Chọn trường đại học',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: multi.schools.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final s = multi.schools[i];
                            final selected = s.id == active.id;
                            return LiquidGlassCard(
                              borderRadius: 18,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              onTap: () async {
                                await sheetRef
                                    .read(multiSchoolProvider.notifier)
                                    .selectSchool(s);
                                sheetRef
                                    .read(tnutApiClientProvider)
                                    .updateBaseUrl(s.normalizedBaseUrl);
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop();
                                }
                              },
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor:
                                        s.accentColor.withValues(alpha: 0.16),
                                    child: Text(
                                      s.shortName.isNotEmpty
                                          ? s.shortName.substring(
                                              0,
                                              s.shortName.length > 3
                                                  ? 3
                                                  : s.shortName.length,
                                            )
                                          : 'SV',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: s.accentColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          s.normalizedBaseUrl,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (s.isCustom)
                                    IconButton(
                                      tooltip: 'Xóa trường',
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: scheme.error,
                                      ),
                                      onPressed: () => sheetRef
                                          .read(multiSchoolProvider.notifier)
                                          .removeCustomSchool(s.id),
                                    ),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: s.accentColor,
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      LiquidGlassButton(
                        label: 'Thêm trường khác',
                        icon: Icons.add_rounded,
                        color: active.accentColor,
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openAddSchoolSheet();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openAddSchoolSheet() async {
    final shortCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final addFormKey = GlobalKey<FormState>();
    var backendType = PortalBackendType.aqtechEdusoft;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final viewInsets = MediaQuery.of(ctx).viewInsets;
            return Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + viewInsets.bottom),
              child: LiquidGlassCard(
                borderRadius: 28,
                blur: 24,
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: addFormKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Thêm trường đại học',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: shortCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            labelText: 'Tên viết tắt (VD: TNUS, ICTU)',
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Nhập tên viết tắt'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: InputDecoration(
                            labelText: 'Tên đầy đủ của trường',
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Nhập tên trường'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: 'Địa chỉ cổng SV (https://...)',
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          validator: (v) {
                            final text = (v ?? '').trim();
                            if (!text.startsWith('http://') &&
                                !text.startsWith('https://')) {
                              return 'URL phải bắt đầu bằng https:// hoặc http://';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('API AQTech / Edusoft'),
                              selected: backendType ==
                                  PortalBackendType.aqtechEdusoft,
                              onSelected: (_) => setModalState(
                                () => backendType =
                                    PortalBackendType.aqtechEdusoft,
                              ),
                            ),
                            ChoiceChip(
                              label: const Text('Chỉ mở cổng Web'),
                              selected: backendType ==
                                  PortalBackendType.webPortalOnly,
                              onSelected: (_) => setModalState(
                                () => backendType =
                                    PortalBackendType.webPortalOnly,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        LiquidGlassButton(
                          label: 'Lưu & Chọn trường này',
                          icon: Icons.check_rounded,
                          color: const Color(0xFF0EA5E9),
                          onPressed: () async {
                            if (!(addFormKey.currentState?.validate() ??
                                false)) {
                              return;
                            }
                            final added = await ref
                                .read(multiSchoolProvider.notifier)
                                .addCustomSchool(
                                  shortName: shortCtrl.text,
                                  fullName: nameCtrl.text,
                                  baseUrl: urlCtrl.text,
                                  backendType: backendType,
                                );
                            ref
                                .read(tnutApiClientProvider)
                                .updateBaseUrl(added.normalizedBaseUrl);
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    shortCtrl.dispose();
    nameCtrl.dispose();
    urlCtrl.dispose();
  }

  @override
  void dispose() {
    _mssvCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final multiSchool = ref.watch(multiSchoolProvider);
    final school = multiSchool.activeSchool ?? SchoolRegistry.tnut;
    final isWebOnly = school.backendType == PortalBackendType.webPortalOnly;
    final scheme = Theme.of(context).colorScheme;

    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: scheme.error,
            duration: const Duration(seconds: 5),
          ),
        );
        ref.read(authControllerProvider.notifier).clearError();
      }
    });

    return Scaffold(
      body: LiquidGlassBackground(
        accentColor: school.accentColor,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.school_rounded,
                      size: 64,
                      color: school.accentColor,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Cổng Sinh Viên ${school.shortName}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _demoMode
                          ? 'Đang bật chế độ xem thử giao diện mẫu'
                          : 'Kết nối tới ${school.normalizedBaseUrl}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 18),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      onTap: _openSchoolPickerSheet,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: school.accentColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.account_balance_rounded,
                              size: 20,
                              color: school.accentColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  school.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  isWebOnly
                                      ? 'Chế độ cổng Web'
                                      : 'Native API • Bấm để đổi trường',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.swap_horiz_rounded),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    LiquidGlassCard(
                      borderRadius: 26,
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isWebOnly && !_demoMode) ...[
                              Text(
                                '${school.shortName} được cấu hình ở chế độ cổng Web. Bạn có thể mở trực tiếp cổng sinh viên trong ứng dụng.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 14),
                              LiquidGlassButton(
                                label: 'Mở cổng Web ${school.shortName}',
                                icon: Icons.open_in_new_rounded,
                                color: school.accentColor,
                                onPressed: () => _openWebPortalOnly(school),
                              ),
                            ] else ...[
                              TextFormField(
                                controller: _mssvCtrl,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                decoration: InputDecoration(
                                  labelText: 'Mã số sinh viên (MSSV)',
                                  prefixIcon: const Icon(Icons.badge_outlined),
                                  filled: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Vui lòng nhập MSSV'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Mật khẩu',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  filled: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Vui lòng nhập mật khẩu'
                                    : null,
                              ),
                              const SizedBox(height: 6),
                              CheckboxListTile(
                                value: _rememberMe,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: const Text(
                                  'Ghi nhớ tài khoản trên máy này',
                                ),
                                onChanged: (v) =>
                                    setState(() => _rememberMe = v ?? false),
                              ),
                              const SizedBox(height: 6),
                              LiquidGlassButton(
                                label: _demoMode
                                    ? 'Vào chế độ mẫu'
                                    : 'Đăng nhập ${school.shortName}',
                                icon: Icons.login_rounded,
                                color: school.accentColor,
                                loading: auth.loading,
                                onPressed: _submit,
                              ),
                            ],
                            const Divider(height: 22),
                            SwitchListTile(
                              value: _demoMode,
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Dùng thử dữ liệu mẫu'),
                              subtitle: const Text(
                                'Xem nhanh giao diện trước khi đăng nhập tài khoản thật',
                              ),
                              onChanged: (v) => setState(() => _demoMode = v),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
