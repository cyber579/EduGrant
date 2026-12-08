import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/app_toast.dart';
import '../../services/supabase_service.dart';
import '../../models/registration.dart';
import '../../models/scholarship.dart';
import '../../models/score.dart';
import '../auth/auth_controller.dart';
import '../scholarships/scholarship_list_screen.dart';
import '../verification/admin_document_verification_screen.dart';

final scoresMapProvider = FutureProvider.autoDispose<Map<String, List<Score>>>((ref) async {
  final regs = await ref.watch(adminRegistrationsProvider.future);
  final ids = regs.map((r) => r.id).toList();
  if (ids.isEmpty) return {};
  return await SupabaseService.instance.getScoresForRegistrations(ids);
});

class RankedCandidate {
  final Registration registration;
  final double finalScore;
  final bool hasScore;
  final Map<String, double> criterionScores;
  final String notes;

  const RankedCandidate({
    required this.registration,
    required this.finalScore,
    required this.hasScore,
    required this.criterionScores,
    required this.notes,
  });
}

class AdminScoringScreen extends ConsumerStatefulWidget {
  const AdminScoringScreen({super.key});

  @override
  ConsumerState<AdminScoringScreen> createState() => _AdminScoringScreenState();
}

class _AdminScoringScreenState extends ConsumerState<AdminScoringScreen> {
  String? _selectedScholarshipId;

  double _computeWeightedFinal(
    List<Criterion> criteria,
    Map<String, double> rawByCriterion,
  ) {
    if (criteria.isEmpty || rawByCriterion.isEmpty) return 0.0;
    double weightedSum = 0.0;
    double totalWeight = 0.0;
    for (final c in criteria) {
      final raw = rawByCriterion[c.id] ?? 0.0;
      weightedSum += (raw * c.weight) / 100.0;
      totalWeight += c.weight;
    }
    if (totalWeight <= 0) return 0.0;
    return double.parse(((weightedSum * 100.0) / totalWeight).toStringAsFixed(2));
  }

  void _showScoringDialog(RankedCandidate candidate, List<Criterion> criteria) {
    final Map<String, TextEditingController> controllers = {};
    for (final c in criteria) {
      final existing = candidate.criterionScores[c.id];
      controllers[c.id] = TextEditingController(
        text: existing != null ? existing.toStringAsFixed(0) : '',
      );
    }

    final notesController = TextEditingController(text: candidate.notes);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Penilaian: ${candidate.registration.student?.profile?.fullName ?? "Mahasiswa"}',
          style: const TextStyle(fontSize: 16),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Program: ${candidate.registration.scholarshipProgram?.name ?? ""}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              ...criteria.map((c) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('Bobot: ${c.weight.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 11, color: AppColors.primary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Skor (0-100)',
                          hint: '0 - 100',
                          controller: controllers[c.id],
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              CustomTextField(
                label: 'Catatan Penilai (Opsional)',
                controller: notesController,
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final Map<String, double> scoresMap = {};
              for (final c in criteria) {
                final val = double.tryParse(controllers[c.id]?.text.trim() ?? '');
                if (val == null || val < 0 || val > 100) {
                  AppToast.show(dialogContext, 'Skor "${c.name}" harus angka 0 sampai 100.', type: ToastType.error);
                  return;
                }
                scoresMap[c.id] = val;
              }

              final user = ref.read(authProvider).user;
              if (user == null) return;
              Navigator.pop(dialogContext);

              try {
                final finalScore = await SupabaseService.instance.saveScores(
                  registrationId: candidate.registration.id,
                  scoresByCriteria: scoresMap,
                  evaluatorProfileId: user.id,
                  generalNotes: notesController.text.trim(),
                );

                ref.invalidate(adminRegistrationsProvider);
                ref.invalidate(scoresMapProvider);
                if (mounted) {
                  AppToast.show(context, 'Penilaian tersimpan. Nilai Akhir: $finalScore', type: ToastType.success);
                }
              } catch (e) {
                if (mounted) {
                  AppToast.show(context, 'Gagal menyimpan skor: $e', type: ToastType.error);
                }
              }
            },
            child: const Text('Simpan Nilai'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final scholarshipsAsync = ref.watch(scholarshipListProvider);
    final regsAsync = ref.watch(adminRegistrationsProvider);
    final scoresAsync = ref.watch(scoresMapProvider);

    return ResponsiveLayout(
      currentRoute: '/admin-scoring',
      user: user,
      title: 'Meja Penilaian & Pemeringkatan (Scoring & Ranking)',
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
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.rule, color: AppColors.primary, size: 24),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Aturan Integritas Sistem: Hanya kandidat yang seluruh dokumen wajibnya telah Terverifikasi yang dapat dinilai dan diperingkatkan.',
                        style: TextStyle(fontSize: 13, color: AppColors.navyDark, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            scholarshipsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Error: $err'),
              data: (programs) {
                if (programs.isEmpty) return const Text('Belum ada program beasiswa.');

                _selectedScholarshipId ??= programs.first.id;
                final selectedProg = programs.firstWhere(
                  (p) => p.id == _selectedScholarshipId,
                  orElse: () => programs.first,
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Text('Pilih Program Beasiswa: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButton<String>(
                                value: _selectedScholarshipId,
                                isExpanded: true,
                                underline: const SizedBox.shrink(),
                                items: programs.map((p) {
                                  return DropdownMenuItem(
                                    value: p.id,
                                    child: Text(p.name, style: const TextStyle(fontSize: 13)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedScholarshipId = val);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    regsAsync.when(
                      loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
                      error: (err, _) => Text('Error: $err'),
                      data: (allRegs) {
                        final eligibleRegs = allRegs.where((r) =>
                            r.scholarshipProgramId == _selectedScholarshipId &&
                            (r.status == 'administration_verified' ||
                                r.status == 'in_selection' ||
                                r.status == 'accepted' ||
                                r.status == 'rejected')).toList();

                        if (eligibleRegs.isEmpty) {
                          return const Card(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                child: Text('Belum ada pendaftar yang lolos verifikasi administrasi untuk program ini.'),
                              ),
                            ),
                          );
                        }

                        final scoreMap = scoresAsync.valueOrNull ?? {};
                        final candidates = eligibleRegs.map((reg) {
                          final regScores = scoreMap[reg.id] ?? [];
                          final rawByCrit = <String, double>{};
                          for (final sc in regScores) {
                            rawByCrit[sc.criterionId] = sc.rawScore;
                          }
                          final finalScore = _computeWeightedFinal(selectedProg.criteria, rawByCrit);
                          return RankedCandidate(
                            registration: reg,
                            finalScore: finalScore,
                            hasScore: regScores.isNotEmpty,
                            criterionScores: rawByCrit,
                            notes: regScores.isNotEmpty ? (regScores.first.notes ?? '') : '',
                          );
                        }).toList();

                        candidates.sort((a, b) => b.finalScore.compareTo(a.finalScore));

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Ranking Kandidat (${candidates.length} Mahasiswa)',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      'Kuota: ${selectedProg.quota} Penerima',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ],
                                ),
                                const Divider(height: 24),
                                ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: candidates.length,
                                  itemBuilder: (context, idx) {
                                    final item = candidates[idx];
                                    final reg = item.registration;
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 18,
                                                  backgroundColor: item.hasScore ? AppColors.primary : AppColors.border,
                                                  child: Text(
                                                    item.hasScore ? '#${idx + 1}' : '-',
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 12,
                                                      color: item.hasScore ? Colors.white : AppColors.textMuted,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        reg.student?.profile?.fullName ?? 'Mahasiswa',
                                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                      ),
                                                      Text(
                                                        'NIM: ${reg.student?.nim ?? "-"} • IPK: ${reg.student?.gpa.toStringAsFixed(2) ?? "-"} • Skor Akhir: ${item.hasScore ? item.finalScore.toStringAsFixed(2) : "Belum Dinilai"}',
                                                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              StatusBadge.fromStatus(reg.status),
                                              const SizedBox(width: 10),
                                              CustomButton(
                                                label: item.hasScore ? 'Edit Nilai' : 'Beri Nilai',
                                                icon: Icons.edit_note,
                                                onPressed: () => _showScoringDialog(item, selectedProg.criteria),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
}
