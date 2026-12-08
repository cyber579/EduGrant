import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/app_toast.dart';
import 'auth_controller.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _facultyController = TextEditingController(text: 'Teknologi Informasi');
  final _studyProgramController = TextEditingController(text: 'Teknik Informatika');
  final _semesterController = TextEditingController(text: '3');
  final _gpaController = TextEditingController(text: '3.65');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _facultyController.dispose();
    _studyProgramController.dispose();
    _semesterController.dispose();
    _gpaController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final studentMeta = {
      'nim': _nimController.text.trim(),
      'faculty': _facultyController.text.trim(),
      'study_program': _studyProgramController.text.trim(),
      'semester': int.tryParse(_semesterController.text.trim()) ?? 1,
      'gpa': double.tryParse(_gpaController.text.trim()) ?? 3.50,
    };

    final success = await ref.read(authProvider.notifier).signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _nameController.text.trim(),
          studentMeta: studentMeta,
        );

    if (mounted) {
      if (success) {
        final auth = ref.read(authProvider);
        if (auth.warningMessage != null) {
          AppToast.show(context, auth.warningMessage!, type: ToastType.warning);
        } else if (!auth.isAuthenticated) {
          AppToast.show(
            context,
            'Pendaftaran akun berhasil! Silakan cek dan konfirmasi email Anda terlebih dahulu sebelum masuk.',
            type: ToastType.success,
          );
        } else {
          AppToast.show(context, 'Pendaftaran akun dan profil berhasil!', type: ToastType.success);
        }
        if (!auth.isAuthenticated) {
          context.go('/login');
        }
      } else {
        final err = ref.read(authProvider).errorMessage ?? 'Gagal mendaftar akun.';
        AppToast.show(context, err, type: ToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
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
                      Text('Edu', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.navyDark)),
                      Text('Grant', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pendaftaran Akun Mahasiswa Baru',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                  ),
                  const SizedBox(height: 20),

                  CustomTextField(
                    label: 'Nama Lengkap Sesuai KTP',
                    hint: 'Nama Lengkap Mahasiswa',
                    controller: _nameController,
                    validator: AppValidators.requiredField,
                    isRequired: true,
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'NIM',
                          hint: '220101001',
                          controller: _nimController,
                          validator: AppValidators.nim,
                          isRequired: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Semester',
                          hint: '1 - 8',
                          controller: _semesterController,
                          keyboardType: TextInputType.number,
                          validator: AppValidators.requiredField,
                          isRequired: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'Fakultas',
                          controller: _facultyController,
                          isRequired: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Program Studi',
                          controller: _studyProgramController,
                          isRequired: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    label: 'Indeks Prestasi Kumulatif (IPK)',
                    hint: '3.75',
                    controller: _gpaController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: AppValidators.gpa,
                    isRequired: true,
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    label: 'Alamat Email Mahasiswa',
                    hint: 'nama@student.ac.id',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.email,
                    isRequired: true,
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    label: 'Kata Sandi',
                    hint: 'Minimal 6 karakter',
                    controller: _passwordController,
                    obscureText: true,
                    validator: AppValidators.password,
                    isRequired: true,
                  ),
                  const SizedBox(height: 24),

                  CustomButton(
                    label: 'Daftar Akun Sekarang →',
                    isFullWidth: true,
                    isLoading: authState.isLoading,
                    onPressed: _handleRegister,
                  ),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Sudah punya akun? ', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      GestureDetector(
                        onTap: () => context.go('/login'),
                        child: const Text('Masuk di sini', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
