import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/app_toast.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _selectedRole = 'student';
  ConnectionCheckResult? _connectionResult;
  bool _isRetryingConnection = false;
  String? _loginError;

  @override
  void initState() {
    super.initState();
    _checkBackendStatus();
  }

  Future<void> _checkBackendStatus() async {
    final res = await SupabaseService.instance.testConnection();
    if (mounted) {
      setState(() => _connectionResult = res);
    }
  }

  Future<void> _retryConnection() async {
    setState(() => _isRetryingConnection = true);
    await ref.read(authProvider.notifier).reinitializeSupabaseSession();
    final res = await SupabaseService.instance.testConnection();
    if (mounted) {
      setState(() {
        _connectionResult = res;
        _isRetryingConnection = false;
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loginError = null);

    final success = await ref.read(authProvider.notifier).signIn(
          _emailController.text,
          _passwordController.text,
          expectedRole: _selectedRole,
        );

    if (!mounted) return;
    if (success) {
      final warning = ref.read(authProvider).warningMessage;
      if (warning != null) {
        AppToast.show(context, warning, type: ToastType.warning);
      } else {
        AppToast.show(context, 'Berhasil masuk ke portal EduGrant', type: ToastType.success);
      }
      if (_selectedRole == 'admin') {
        context.go('/admin-dashboard');
      } else {
        context.go('/student-dashboard');
      }
    } else {
      final err = ref.read(authProvider).errorMessage ?? 'Gagal masuk. Periksa email dan password.';
      setState(() => _loginError = err);
      AppToast.show(context, err, type: ToastType.error);
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _loginError = null);
    final ok = await ref.read(authProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    if (!ok) {
      final err = ref.read(authProvider).errorMessage ?? 'Google Login gagal.';
      setState(() => _loginError = err);
      AppToast.show(context, err, type: ToastType.error);
    } else {
      AppToast.show(
        context,
        'Dialihkan ke Google Sign-In. Setelah otorisasi, sesi mahasiswa akan aktif otomatis.',
        type: ToastType.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('🎓 ', style: TextStyle(fontSize: 26)),
                      Text(
                        'Edu',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                      ),
                      Text(
                        'Grant',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Portal Masuk Pengelolaan Beasiswa Terpadu',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 20),

                  const Text(
                    'Selamat Datang Kembali',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Masuk dengan akun terdaftar atau Google Login untuk melanjutkan.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),

                  const Text(
                    'Masuk Sebagai',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedRole,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(
                            value: 'student',
                            child: Text('👨‍🎓 Mahasiswa', style: TextStyle(fontSize: 14)),
                          ),
                          DropdownMenuItem(
                            value: 'admin',
                            child: Text('👨‍💼 Administrator / Panitia', style: TextStyle(fontSize: 14)),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedRole = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    label: 'Alamat Email',
                    hint: 'nama@email.ac.id',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.email,
                    isRequired: true,
                    prefixIcon: const Icon(Icons.email_outlined, size: 20, color: AppColors.textLight),
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    label: 'Kata Sandi',
                    hint: '••••••••',
                    controller: _passwordController,
                    obscureText: true,
                    validator: AppValidators.password,
                    isRequired: true,
                    prefixIcon: const Icon(Icons.lock_outline, size: 20, color: AppColors.textLight),
                  ),
                  if (_loginError != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _loginError!,
                              style: const TextStyle(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  CustomButton(
                    label: 'Masuk ke Portal →',
                    isFullWidth: true,
                    isLoading: authState.isLoading,
                    onPressed: _handleLogin,
                  ),
                  const SizedBox(height: 12),

                  // Google OAuth Button (Mahasiswa)
                  OutlinedButton.icon(
                    onPressed: authState.isLoading ? null : _handleGoogleLogin,
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 24, color: AppColors.danger),
                    label: const Text('Masuk dengan Google (Mahasiswa)'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      foregroundColor: AppColors.navyDark,
                      side: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Mahasiswa belum punya akun? ',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/register'),
                        child: const Text(
                          'Daftar di sini',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  if (_connectionResult != null && !_connectionResult!.ok) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.danger),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Gagal terhubung ke server Supabase: ${_connectionResult!.message}',
                              style: const TextStyle(fontSize: 12, color: AppColors.danger),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: _isRetryingConnection ? null : _retryConnection,
                            child: Text(_isRetryingConnection ? 'Memeriksa...' : 'Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
