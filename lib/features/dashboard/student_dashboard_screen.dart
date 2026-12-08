import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../../services/supabase_service.dart';
import '../../models/registration.dart';
import '../auth/auth_controller.dart';
import '../documents/document_completeness_checker.dart';
import '../notifications/deadline_notifications_screen.dart';

final studentActiveRegistrationProvider = FutureProvider.autoDispose<Registration?>((ref) async {
  final authState = ref.watch(authProvider);
  final student = authState.student;
  if (student == null) {
    return null;
  }
  if (!SupabaseService.instance.isInitialized) {
    final ok = await SupabaseService.instance.ensureInitialized();
    if (!ok) {
      throw Exception('Tidak dapat terhubung ke server Supabase.');
    }
  }
  return await SupabaseService.instance.getRegistrationByStudent(student.id);
});

class StudentDashboardScreen extends ConsumerWidget {
  const StudentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final student = authState.student;
    final regAsync = ref.watch(studentActiveRegistrationProvider);
    final notifAsync = ref.watch(notificationsProvider);

    return ResponsiveLayout(
      currentRoute: '/student-dashboard',
      user: user,
      title: 'Dashboard Mahasiswa',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0B192C), Color(0xFF1E3E62)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white24,
                      child: Text(
                        user?.fullName.isNotEmpty == true ? user!.fullName[0].toUpperCase() : 'M',
                        style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Selamat Datang, ${user?.fullName ?? "Mahasiswa"}!',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            student != null
                                ? 'NIM: ${student.nim} • ${student.faculty} • IPK: ${student.gpa.toStringAsFixed(2)}'
                                : 'Profil akademik belum dilengkapi. Silakan lengkapi saat mendaftar beasiswa.',
                            style: const TextStyle(fontSize: 13, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Upcoming Deadline Alert Banner
            notifAsync.maybeWhen(
              data: (notifs) {
                final urgent = notifs.where((n) => !n.isExpired && !n.isRead).toList();
                if (urgent.isEmpty) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active, color: AppColors.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${urgent.length} pengingat tenggat waktu beasiswa mendekati batas akhir (${urgent.first.title}).',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/notifications'),
                        child: const Text('Lihat'),
                      ),
                    ],
                  ),
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),

            regAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Gagal memuat status pendaftaran: $err'),
                ),
              ),
              data: (reg) {
                if (reg == null) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Belum Ada Pendaftaran Aktif',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Telusuri program beasiswa aktif atau periksa rekomendasi program yang sesuai dengan IPK dan profil Anda.',
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              CustomButton(
                                label: 'Lihat Program Beasiswa →',
                                onPressed: () => context.go('/scholarships'),
                              ),
                              CustomButton(
                                label: 'Cek Rekomendasi Beasiswa',
                                variant: ButtonVariant.outline,
                                icon: Icons.auto_awesome_outlined,
                                onPressed: () => context.go('/recommendations'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final reqDocs = reg.scholarshipProgram?.requiredDocuments ?? [];
                final report = DocumentCompletenessChecker.evaluate(
                  requiredDocuments: reqDocs,
                  uploadedDocuments: reg.uploadedDocuments,
                );

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    reg.registrationNumber,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    reg.scholarshipProgram?.name ?? 'Program Beasiswa Terdaftar',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge.fromStatus(reg.status),
                          ],
                        ),
                        const Divider(height: 28),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Kelayakan Administrasi:', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                            Text(
                              reg.administrationStatus,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: reg.isAdministrationVerified ? AppColors.success : AppColors.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Berkas Wajib: ${report.verifiedRequired}/${report.totalRequired} Terverifikasi (${report.uploadedRequired}/${report.totalRequired} Diunggah)',
                              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                            Text(
                              '${(report.verifiedCompletenessRatio * 100).toInt()}%',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: report.verifiedCompletenessRatio,
                            minHeight: 8,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              reg.isAdministrationVerified ? AppColors.success : AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: CustomButton(
                                label: 'Kelola Dokumen',
                                variant: ButtonVariant.outline,
                                icon: Icons.description_outlined,
                                onPressed: () => context.go('/documents'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: CustomButton(
                                label: 'Status Seleksi',
                                icon: Icons.history_outlined,
                                onPressed: () => context.go('/application-status'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            const Text(
              'Akses Cepat Portal',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth > 700 ? 3 : 1;
                return GridView.count(
                  crossAxisCount: crossAxisCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 2.3,
                  children: [
                    _buildQuickCard(
                      context,
                      title: 'Rekomendasi Beasiswa',
                      subtitle: 'Kecocokan profil & prediksi kelayakan ML',
                      icon: Icons.auto_awesome_outlined,
                      color: AppColors.purple,
                      onTap: () => context.go('/recommendations'),
                    ),
                    _buildQuickCard(
                      context,
                      title: 'Notifikasi Deadline',
                      subtitle: 'Pantau tenggat waktu agar tidak terlewat',
                      icon: Icons.notifications_active_outlined,
                      color: AppColors.warning,
                      onTap: () => context.go('/notifications'),
                    ),
                    _buildQuickCard(
                      context,
                      title: 'Arsip Berkas Pribadi',
                      subtitle: 'Simpan KTM, KTP, CV, Transkrip siap pakai ulang',
                      icon: Icons.folder_shared_outlined,
                      color: AppColors.primary,
                      onTap: () => context.go('/document-vault'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
