import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/custom_button.dart';
import '../../services/supabase_service.dart';
import '../auth/auth_controller.dart';

final adminStatsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  return await SupabaseService.instance.getAdminStatistics();
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final statsAsync = ref.watch(adminStatsProvider);

    return ResponsiveLayout(
      currentRoute: '/admin-dashboard',
      user: user,
      title: 'Dashboard Administrator EduGrant',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Admin Banner Header
            Card(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3E62), Color(0xFF0B192C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white24,
                      child: Icon(Icons.admin_panel_settings_outlined, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Panel Pengelolaan & Seleksi Beasiswa',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Selamat bekerja, ${user?.fullName ?? "Administrator"}. Pantau antrean berkas dan proses scoring pendaftar.',
                            style: const TextStyle(fontSize: 13, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Live KPI Metrics Grid
            const Text(
              'Statistik Operasional & Seleksi (Live KPI)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
            ),
            const SizedBox(height: 14),

            statsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
              error: (err, _) => Card(
                child: Padding(padding: const EdgeInsets.all(16), child: Text('Gagal memuat statistik: $err')),
              ),
              data: (stats) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    int crossAxisCount = 4;
                    if (constraints.maxWidth < 650) {
                      crossAxisCount = 2;
                    } else if (constraints.maxWidth < 1000) {
                      crossAxisCount = 3;
                    }

                    return GridView.count(
                      crossAxisCount: crossAxisCount,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      childAspectRatio: 1.8,
                      children: [
                        _buildKpiCard(
                          title: 'Program Beasiswa',
                          value: '${stats["totalScholarships"] ?? 3}',
                          icon: Icons.school_outlined,
                          color: AppColors.primary,
                        ),
                        _buildKpiCard(
                          title: 'Total Pendaftar',
                          value: '${stats["totalRegistrations"] ?? 5}',
                          icon: Icons.people_outline,
                          color: AppColors.navySidebar,
                        ),
                        _buildKpiCard(
                          title: 'Antrean Verifikasi',
                          value: '${stats["docPending"] ?? 4}',
                          icon: Icons.hourglass_top_outlined,
                          color: AppColors.info,
                        ),
                        _buildKpiCard(
                          title: 'Perlu Perbaikan',
                          value: '${stats["docRevision"] ?? 1}',
                          icon: Icons.warning_amber_rounded,
                          color: AppColors.warning,
                        ),
                        _buildKpiCard(
                          title: 'Berkas Terverifikasi',
                          value: '${stats["docVerified"] ?? 12}',
                          icon: Icons.check_circle_outline,
                          color: AppColors.success,
                        ),
                        _buildKpiCard(
                          title: 'Kandidat Siap Nilai',
                          value: '${stats["eligibleApplicants"] ?? 2}',
                          icon: Icons.fact_check_outlined,
                          color: AppColors.purple,
                        ),
                        _buildKpiCard(
                          title: 'Lolos Seleksi Akhir',
                          value: '${stats["totalAccepted"] ?? 1}',
                          icon: Icons.emoji_events_outlined,
                          color: AppColors.success,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 28),

            // Quick Actions & Management Meja
            const Text(
              'Akses Modul Pengelolaan Administrator',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'Kelola Program Beasiswa',
                    icon: Icons.add_circle_outline,
                    onPressed: () => context.go('/admin-scholarships'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    label: 'Meja Verifikasi Berkas',
                    icon: Icons.fact_check_outlined,
                    variant: ButtonVariant.outline,
                    onPressed: () => context.go('/admin-documents'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    label: 'Penilaian & Ranking',
                    icon: Icons.assessment_outlined,
                    variant: ButtonVariant.secondary,
                    onPressed: () => context.go('/admin-scoring'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                ),
                Icon(icon, size: 20, color: color),
              ],
            ),
            Text(
              value,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
