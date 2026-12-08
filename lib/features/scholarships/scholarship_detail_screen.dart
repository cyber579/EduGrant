import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../../services/supabase_service.dart';
import '../../models/scholarship.dart';
import '../auth/auth_controller.dart';

final scholarshipDetailProvider = FutureProvider.family.autoDispose<ScholarshipProgram?, String>((ref, id) async {
  if (!SupabaseService.instance.isInitialized) {
    final ok = await SupabaseService.instance.ensureInitialized();
    if (!ok) {
      throw Exception('Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda.');
    }
  }
  return await SupabaseService.instance.getScholarshipById(id);
});

class ScholarshipDetailScreen extends ConsumerWidget {
  final String scholarshipId;

  const ScholarshipDetailScreen({super.key, required this.scholarshipId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final progAsync = ref.watch(scholarshipDetailProvider(scholarshipId));

    return ResponsiveLayout(
      currentRoute: '/scholarships',
      user: user,
      title: 'Detail Program Beasiswa',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: progAsync.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Gagal memuat detail beasiswa: ${err.toString().replaceAll("Exception: ", "")}',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(scholarshipDetailProvider(scholarshipId)),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (prog) {
          if (prog == null) {
            return const Center(child: Text('Program beasiswa tidak ditemukan.'));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              prog.code,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                            StatusBadge.fromStatus(prog.effectiveStatus),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          prog.name,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Penyelenggara: ${prog.organizer} • Periode: ${prog.period}',
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Batas Pendaftaran: ${AppFormatters.date(prog.registrationDeadline)} (${prog.isExpired ? "Telah Berakhir" : "${prog.daysRemaining} hari tersisa"})',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: prog.isExpired ? AppColors.danger : AppColors.primary,
                          ),
                        ),
                        const Divider(height: 28),
                        Text(
                          prog.description ?? 'Program bantuan pendanaan pendidikan bagi mahasiswa.',
                          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.5),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.successLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.card_giftcard, color: AppColors.success, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Cakupan: ${prog.coverage ?? "Bantuan Biaya UKT Penuh"}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.success, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Persyaratan Kualifikasi Mahasiswa',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                        ),
                        const SizedBox(height: 12),
                        if (prog.requirements.isEmpty)
                          const Text('Persyaratan umum mengikuti kebijakan perguruan tinggi.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
                        else
                          ...prog.requirements.map((req) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.check_circle, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        req.requirementText,
                                        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dokumen Persyaratan yang Harus Diunggah',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Format yang didukung: PDF, JPG, JPEG, PNG (Maksimal 5 MB per berkas).',
                          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 14),
                        if (prog.requiredDocuments.isEmpty)
                          const Text('Belum ada dokumen khusus yang ditentukan.', style: TextStyle(fontSize: 13))
                        else
                          ...prog.requiredDocuments.map((doc) => Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.insert_drive_file_outlined, color: AppColors.primary, size: 22),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(doc.documentName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                          if (doc.description != null && doc.description!.isNotEmpty)
                                            Text(doc.description!, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                        ],
                                      ),
                                    ),
                                    StatusBadge(
                                      label: doc.isRequired ? 'Wajib' : 'Opsional',
                                      type: doc.isRequired ? BadgeType.danger : BadgeType.neutral,
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Kriteria Penilaian & Bobot (Weighted Criteria)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                        ),
                        const SizedBox(height: 14),
                        if (prog.criteria.isEmpty)
                          const Text('Kriteria penilaian internal panitia.', style: TextStyle(fontSize: 13))
                        else
                          ...prog.criteria.map((c) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.navyDark,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            c.code,
                                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(c.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                      ],
                                    ),
                                    Text(
                                      '${c.weight.toStringAsFixed(0)}%',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                if (user?.isAdmin == true)
                  CustomButton(
                    label: '✏️ Edit Konfigurasi Program Ini',
                    isFullWidth: true,
                    onPressed: () => context.go('/admin-scholarship-edit/${prog.id}'),
                  )
                else if (prog.programScope == 'external' && (prog.externalUrl ?? '').isNotEmpty)
                  CustomButton(
                    label: '🔗 Buka Portal Pendaftaran Eksternal',
                    isFullWidth: true,
                    onPressed: prog.isOpen
                        ? () => launchUrl(Uri.parse(prog.externalUrl!), mode: LaunchMode.externalApplication)
                        : null,
                  )
                else
                  CustomButton(
                    label: prog.isOpen
                        ? 'Daftar Program Beasiswa Ini Sekarang →'
                        : 'Pendaftaran Sudah Ditutup / Berakhir',
                    isFullWidth: true,
                    onPressed: prog.isOpen
                        ? () => context.go('/application?scholarshipId=${prog.id}')
                        : null,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
