import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/registration.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../auth/auth_controller.dart';
import '../documents/document_completeness_checker.dart';
import 'admin_document_verification_screen.dart';

class AdminApplicantsScreen extends ConsumerStatefulWidget {
  const AdminApplicantsScreen({super.key});

  @override
  ConsumerState<AdminApplicantsScreen> createState() => _AdminApplicantsScreenState();
}

class _AdminApplicantsScreenState extends ConsumerState<AdminApplicantsScreen> {
  String _search = '';

  void _showDossierDialog(Registration reg) {
    final std = reg.student;
    final reqDocs = reg.scholarshipProgram?.requiredDocuments ?? [];
    final report = DocumentCompletenessChecker.evaluate(
      requiredDocuments: reqDocs,
      uploadedDocuments: reg.uploadedDocuments,
    );

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Dossier Pendaftar: ${std?.profile?.fullName ?? "Mahasiswa"}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('No. Registrasi: ${reg.registrationNumber}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
              Text('Program: ${reg.scholarshipProgram?.name ?? "-"}'),
              const Divider(),
              Text('NIM: ${std?.nim ?? "-"}'),
              Text('Fakultas / Prodi: ${std?.faculty ?? "-"} / ${std?.studyProgram ?? "-"}'),
              Text('Semester: ${std?.semester ?? "-"} • IPK: ${std?.gpa.toStringAsFixed(2) ?? "-"}'),
              Text('Penghasilan Orang Tua: ${AppFormatters.currency(std?.parentIncome ?? 0)}'),
              Text('Tanggungan Keluarga: ${std?.dependentsCount ?? 1} orang'),
              if ((std?.achievements ?? '').isNotEmpty)
                Text('Prestasi: ${std!.achievements}'),
              const Divider(),
              Text(
                'Kelengkapan Berkas Wajib: ${report.verifiedRequired}/${report.totalRequired} Terverifikasi (${report.uploadedRequired}/${report.totalRequired} Diunggah)',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              ...report.items.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text('• ${item.requirement.documentName}', style: const TextStyle(fontSize: 12))),
                        StatusBadge.fromStatus(item.effectiveStatus),
                      ],
                    ),
                  )),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Tutup')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              context.go('/admin-documents');
            },
            child: const Text('Periksa Berkas'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final regsAsync = ref.watch(adminRegistrationsProvider);

    return ResponsiveLayout(
      currentRoute: '/admin-applicants',
      user: user,
      title: 'Data Pendaftar & Dossier Mahasiswa',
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
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari nama mahasiswa, NIM, atau nomor registrasi...',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                  onChanged: (v) => setState(() => _search = v.toLowerCase()),
                ),
              ),
            ),
            const SizedBox(height: 20),
            regsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
              error: (err, _) => Text('Gagal memuat pendaftar: $err'),
              data: (regs) {
                final filtered = regs.where((r) {
                  if (_search.isEmpty) return true;
                  final name = r.student?.profile?.fullName.toLowerCase() ?? '';
                  final nim = r.student?.nim.toLowerCase() ?? '';
                  final num = r.registrationNumber.toLowerCase();
                  return name.contains(_search) || nim.contains(_search) || num.contains(_search);
                }).toList();

                if (filtered.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('Belum ada data pendaftar yang cocok.')),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final r = filtered[idx];
                    final reqDocs = r.scholarshipProgram?.requiredDocuments ?? [];
                    final report = DocumentCompletenessChecker.evaluate(
                      requiredDocuments: reqDocs,
                      uploadedDocuments: r.uploadedDocuments,
                    );

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r.student?.profile?.fullName ?? "Mahasiswa"} (${r.student?.nim ?? "-"})',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${r.registrationNumber} • ${r.scholarshipProgram?.name ?? "-"}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'IPK: ${r.student?.gpa.toStringAsFixed(2) ?? "-"} • Berkas Wajib Verified: ${report.verifiedRequired}/${report.totalRequired}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                StatusBadge.fromStatus(r.status),
                                const SizedBox(width: 10),
                                CustomButton(
                                  label: 'Dossier',
                                  variant: ButtonVariant.outline,
                                  onPressed: () => _showDossierDialog(r),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
