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
import '../../models/score.dart';
import '../auth/auth_controller.dart';
import '../verification/admin_document_verification_screen.dart';
import '../selection/admin_scoring_screen.dart';

class AdminResultsScreen extends ConsumerStatefulWidget {
  const AdminResultsScreen({super.key});

  @override
  ConsumerState<AdminResultsScreen> createState() => _AdminResultsScreenState();
}

class _AdminResultsScreenState extends ConsumerState<AdminResultsScreen> {
  double _computeWeightedScore(Registration reg, List<Score> scores) {
    if (reg.result != null) return reg.result!.finalScore;
    final criteria = reg.scholarshipProgram?.criteria ?? [];
    if (criteria.isEmpty || scores.isEmpty) return 0.0;

    final map = <String, double>{};
    for (final s in scores) {
      map[s.criterionId] = s.rawScore;
    }

    double weightedSum = 0.0;
    double totalWeight = 0.0;
    for (final c in criteria) {
      weightedSum += ((map[c.id] ?? 0.0) * c.weight) / 100.0;
      totalWeight += c.weight;
    }
    if (totalWeight <= 0) return 0.0;
    return double.parse(((weightedSum * 100.0) / totalWeight).toStringAsFixed(2));
  }

  void _showPublishDialog(Registration reg, double computedScore, int suggestedRank) {
    final existing = reg.result;
    String decision = existing?.decision ?? 'lolos';
    if (decision == 'menunggu') decision = 'lolos';

    final rankController = TextEditingController(text: '${existing?.rank ?? suggestedRank}');
    final scoreController = TextEditingController(text: computedScore.toStringAsFixed(2));
    final letterNumberController = TextEditingController(
      text: existing?.letterNumber ?? 'SK/EDUG/2026/${suggestedRank.toString().padLeft(3, '0')}',
    );
    final disbursementController = TextEditingController(
      text: existing?.disbursementSchedule ?? 'Pencairan diproses awal bulan depan',
    );
    final congratulationController = TextEditingController(
      text: existing?.congratulationNote ?? 'Selamat atas keberhasilan Anda meraih beasiswa program ini!',
    );

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setModalState) {
          return AlertDialog(
            title: Text(
              'Penetapan SK Resmi: ${reg.student?.profile?.fullName ?? "Mahasiswa"}',
              style: const TextStyle(fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Keputusan Akhir:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('✓ Lolos'),
                          selected: decision == 'lolos',
                          selectedColor: AppColors.success,
                          labelStyle: TextStyle(color: decision == 'lolos' ? Colors.white : AppColors.textPrimary),
                          onSelected: (_) => setModalState(() => decision = 'lolos'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('✕ Tidak Lolos'),
                          selected: decision == 'tidak_lolos',
                          selectedColor: AppColors.danger,
                          labelStyle: TextStyle(color: decision == 'tidak_lolos' ? Colors.white : AppColors.textPrimary),
                          onSelected: (_) => setModalState(() => decision = 'tidak_lolos'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'Peringkat',
                          controller: rankController,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Nilai Akhir',
                          controller: scoreController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (decision == 'lolos') ...[
                    CustomTextField(
                      label: 'Nomor Surat Keputusan (SK) Resmi',
                      controller: letterNumberController,
                      isRequired: true,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'Jadwal Pencairan Dana',
                      controller: disbursementController,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'Catatan Ucapan Resmi',
                      controller: congratulationController,
                      maxLines: 2,
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: decision == 'lolos' ? AppColors.success : AppColors.danger,
                ),
                onPressed: () async {
                  final user = ref.read(authProvider).user;
                  if (user == null) return;
                  Navigator.pop(dialogContext);

                  try {
                    await SupabaseService.instance.publishDecision(
                      registrationId: reg.id,
                      finalScore: double.tryParse(scoreController.text) ?? computedScore,
                      rank: int.tryParse(rankController.text) ?? suggestedRank,
                      decision: decision,
                      letterNumber: decision == 'lolos' ? letterNumberController.text.trim() : null,
                      congratulationNote: decision == 'lolos' ? congratulationController.text.trim() : null,
                      disbursementSchedule: decision == 'lolos' ? disbursementController.text.trim() : null,
                      adminProfileId: user.id,
                    );

                    ref.invalidate(adminRegistrationsProvider);
                    ref.invalidate(scoresMapProvider);
                    if (mounted) {
                      AppToast.show(context, 'Surat Keputusan (SK) resmi berhasil diterbitkan!', type: ToastType.success);
                    }
                  } catch (e) {
                    if (mounted) {
                      AppToast.show(context, 'Gagal mempublikasikan hasil: $e', type: ToastType.error);
                    }
                  }
                },
                child: const Text('Terbitkan SK & Publikasi', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final regsAsync = ref.watch(adminRegistrationsProvider);
    final scoresAsync = ref.watch(scoresMapProvider);

    return ResponsiveLayout(
      currentRoute: '/admin-results',
      user: user,
      title: 'Penetapan Hasil Kelulusan & Penerbitan SK',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(Icons.gavel_rounded, color: AppColors.primary, size: 28),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Penetapan Surat Keputusan (SK) Kelulusan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          SizedBox(height: 2),
                          Text(
                            'Tetapkan status kelulusan peserta berdasarkan skor terhitung, nomor SK resmi, dan jadwal pencairan dana.',
                            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            regsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
              error: (err, _) => Text('Error: $err'),
              data: (registrations) {
                final scoreMap = scoresAsync.valueOrNull ?? {};
                final eligible = registrations.where((r) =>
                    r.status == 'in_selection' ||
                    r.status == 'accepted' ||
                    r.status == 'rejected' ||
                    r.status == 'administration_verified').toList();

                if (eligible.isEmpty) {
                  return const Card(
                    child: Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Belum ada kandidat yang siap ditetapkan hasilnya.'))),
                  );
                }

                final rows = eligible.map((r) {
                  final score = _computeWeightedScore(r, scoreMap[r.id] ?? []);
                  return (reg: r, score: score);
                }).toList();

                rows.sort((a, b) => b.score.compareTo(a.score));

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: rows.length,
                  itemBuilder: (context, idx) {
                    final item = rows[idx];
                    final reg = item.reg;
                    final rank = idx + 1;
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
                                    '#$rank • ${reg.student?.profile?.fullName ?? "Mahasiswa"}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${reg.registrationNumber} • ${reg.scholarshipProgram?.name ?? ""} • Skor Akhir: ${item.score.toStringAsFixed(2)}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                StatusBadge.fromStatus(reg.status),
                                const SizedBox(width: 12),
                                CustomButton(
                                  label: 'Tetapkan Hasil & SK',
                                  icon: Icons.assignment_turned_in_outlined,
                                  onPressed: () => _showPublishDialog(reg, item.score, rank),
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
