import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/app_toast.dart';
import '../auth/auth_controller.dart';
import '../dashboard/student_dashboard_screen.dart';

class StudentResultScreen extends ConsumerWidget {
  const StudentResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final regAsync = ref.watch(studentActiveRegistrationProvider);

    return ResponsiveLayout(
      currentRoute: '/result',
      user: user,
      title: 'Pengumuman Hasil Seleksi Beasiswa',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: regAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
          error: (err, _) => Center(child: Text('Gagal memuat hasil seleksi: $err')),
          data: (reg) {
            final result = reg?.result;

            if (reg == null) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('Belum ada pendaftaran aktif.')),
                ),
              );
            }

            final hasPublishedResult = result != null && result.isPublished;
            final isAccepted = hasPublishedResult && result.isAccepted;
            final isRejected = hasPublishedResult && result.isRejected;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: isAccepted
                          ? AppColors.successLight
                          : (isRejected ? AppColors.dangerLight : Colors.white),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isAccepted
                            ? AppColors.success.withValues(alpha: 0.4)
                            : (isRejected ? AppColors.danger.withValues(alpha: 0.4) : AppColors.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          isAccepted
                              ? Icons.workspace_premium_rounded
                              : (isRejected ? Icons.highlight_off_rounded : Icons.pending_actions_rounded),
                          size: 64,
                          color: isAccepted ? AppColors.success : (isRejected ? AppColors.danger : AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          isAccepted
                              ? 'SELAMAT! ANDA DINYATAKAN LOLOS SELEKSI'
                              : (isRejected ? 'MOHON MAAF, ANDA BELUM LOLOS SELEKSI' : 'HASIL SELEKSI SEDANG DALAM PROSES'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isAccepted ? AppColors.success : (isRejected ? AppColors.danger : AppColors.navyDark),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Program: ${reg.scholarshipProgram?.name ?? "Beasiswa EduGrant"}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Nomor Registrasi: ${reg.registrationNumber}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                        if (hasPublishedResult && result.letterNumber != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Surat Keputusan (SK) Resmi: ${result.letterNumber}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                          ),
                        ],
                        const Divider(height: 32),
                        if (isAccepted) ...[
                          Text(
                            result.congratulationNote ??
                                'Selamat atas capaian prestasi Anda sebagai penerima beasiswa EduGrant.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, height: 1.5),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(
                                  children: [
                                    const Text('Peringkat Seleksi', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Rank ${result.rank}',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ],
                                ),
                                Container(height: 36, width: 1, color: AppColors.border),
                                Column(
                                  children: [
                                    const Text('Skor Akhir Berbobot', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    const SizedBox(height: 4),
                                    Text(
                                      result.finalScore.toStringAsFixed(2),
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.success),
                                    ),
                                  ],
                                ),
                                Container(height: 36, width: 1, color: AppColors.border),
                                Column(
                                  children: [
                                    const Text('Jadwal Pencairan', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    const SizedBox(height: 4),
                                    Text(
                                      result.disbursementSchedule ?? '-',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          CustomButton(
                            label: '🖨️ Cetak / Simpan Bukti Kelulusan',
                            icon: Icons.print_outlined,
                            onPressed: () {
                              AppToast.show(context, 'Gunakan fitur cetak/screenshot bukti SK ${result.letterNumber ?? ""} ini.', type: ToastType.info);
                            },
                          ),
                        ] else if (isRejected) ...[
                          Text(
                            'Skor Akhir: ${result.finalScore.toStringAsFixed(2)} • Peringkat: #${result.rank}.\nTetap semangat dan silakan mencoba kembali pada periode berikutnya.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ] else ...[
                          const Text(
                            'Panitia verifikator dan penilai sedang memproses berkas dan penilaian Anda. Pengumuman resmi akan muncul setelah SK diterbitkan oleh Administrator.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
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
}
