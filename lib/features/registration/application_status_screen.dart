import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../auth/auth_controller.dart';
import '../dashboard/student_dashboard_screen.dart';

class ApplicationStatusScreen extends ConsumerWidget {
  const ApplicationStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final regAsync = ref.watch(studentActiveRegistrationProvider);

    return ResponsiveLayout(
      currentRoute: '/application-status',
      user: user,
      title: 'Status Pendaftaran & Seleksi',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: regAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
          error: (err, _) => Text('Error: $err'),
          data: (reg) {
            if (reg == null) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const Text('Belum ada pendaftaran beasiswa aktif.'),
                      const SizedBox(height: 12),
                      CustomButton(label: 'Daftar Beasiswa', onPressed: () => context.go('/scholarships')),
                    ],
                  ),
                ),
              );
            }

            const isSubmitted = true;
            final isVerified = reg.isAdministrationVerified || reg.isInSelection || reg.isAccepted;
            final isInSelection = reg.isInSelection || reg.isAccepted;
            final isAccepted = reg.isAccepted;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(reg.registrationNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primary)),
                            Text(reg.scholarshipProgram?.name ?? "Program Beasiswa", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        StatusBadge.fromStatus(reg.status),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Timeline Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tahapan Alur Seleksi Beasiswa', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 20),
                        _buildTimelineStep(
                          step: 1,
                          title: '1. Pendaftaran Berhasil Dikirim',
                          desc: 'Data pribadi, akademik, ekonomi, dan berkas persyaratan telah tercatat di sistem.',
                          isCompleted: isSubmitted,
                          isActive: !isVerified,
                        ),
                        _buildTimelineStep(
                          step: 2,
                          title: '2. Verifikasi Berkas Administrasi',
                          desc: reg.adminNotes ?? 'Panitia melakukan telaah keabsahan dokumen persyaratan yang diunggah.',
                          isCompleted: isVerified,
                          isActive: isSubmitted && !isVerified,
                        ),
                        _buildTimelineStep(
                          step: 3,
                          title: '3. Penilaian Berbobot & Pemeringkatan',
                          desc: 'Evaluasi kriteria seleksi berbobot (IPK, Prestasi, Ekonomi) oleh tim penilai.',
                          isCompleted: isInSelection,
                          isActive: isVerified && !isInSelection,
                        ),
                        _buildTimelineStep(
                          step: 4,
                          title: '4. Pengumuman Kelulusan Akhir',
                          desc: 'Penerbitan Surat Keputusan (SK) resmi penerima beasiswa.',
                          isCompleted: isAccepted,
                          isActive: isInSelection && !isAccepted,
                          isLast: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTimelineStep({
    required int step,
    required String title,
    required String desc,
    required bool isCompleted,
    required bool isActive,
    bool isLast = false,
  }) {
    Color stepColor = isCompleted ? AppColors.success : (isActive ? AppColors.primary : AppColors.border);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: stepColor,
              child: isCompleted
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : Text('$step', style: TextStyle(fontSize: 12, color: isActive ? Colors.white : AppColors.textMuted, fontWeight: FontWeight.bold)),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 50,
                color: isCompleted ? AppColors.success : AppColors.border,
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: isActive ? AppColors.primary : AppColors.navyDark)),
                const SizedBox(height: 2),
                Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
