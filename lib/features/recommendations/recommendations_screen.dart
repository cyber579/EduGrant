import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../models/student.dart';
import '../../services/ml_service.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../auth/auth_controller.dart';
import '../scholarships/scholarship_list_screen.dart';
import 'recommendation_engine.dart';

class RecommendationsScreen extends ConsumerStatefulWidget {
  const RecommendationsScreen({super.key});

  @override
  ConsumerState<RecommendationsScreen> createState() => _RecommendationsScreenState();
}

class _RecommendationsScreenState extends ConsumerState<RecommendationsScreen> {
  final Map<String, MlPredictionResult> _mlPredictions = {};
  final Map<String, String> _mlErrors = {};
  final Set<String> _loadingIds = {};

  Future<void> _runMlPrediction(
    Student student,
    ScholarshipRecommendation rec,
  ) async {
    setState(() {
      _loadingIds.add(rec.program.id);
      _mlErrors.remove(rec.program.id);
    });

    try {
      final result = await MlService.instance.predictEligibility(
        gpa: student.gpa,
        semester: student.semester,
        parentIncomeMillion: student.parentIncome / 1000000.0,
        dependentsCount: student.dependentsCount,
        hasAchievements: (student.achievements ?? '').trim().isNotEmpty,
        hasOrganization: (student.organization ?? '').trim().isNotEmpty,
        docCompletenessRatio: 1.0,
        programCategory: rec.program.category,
        minGpaRequired: rec.minGpaRequired ?? 3.0,
      );
      if (mounted) {
        setState(() => _mlPredictions[rec.program.id] = result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _mlErrors[rec.program.id] = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _loadingIds.remove(rec.program.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final student = authState.student;
    final programsAsync = ref.watch(scholarshipListProvider);

    return ResponsiveLayout(
      currentRoute: '/recommendations',
      user: user,
      title: 'Rekomendasi Beasiswa & Prediksi Kelayakan',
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
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rekomendasi Berbasis Profil & Algoritma Machine Learning',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      student == null
                          ? 'Lengkapi profil data mahasiswa (IPK, semester, penghasilan orang tua) untuk melihat analisis kelayakan yang akurat.'
                          : 'Profil Aktif: IPK ${student.gpa.toStringAsFixed(2)} • Semester ${student.semester} • ${student.faculty}',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (student == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Data profil akademik mahasiswa belum ditemukan.'),
                ),
              )
            else
              programsAsync.when(
                loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
                error: (err, _) => Text('Gagal memuat program beasiswa: $err'),
                data: (programs) {
                  final recs = RecommendationEngine.evaluate(
                    student: student,
                    programs: programs,
                  );

                  if (recs.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Belum ada program beasiswa yang tersedia untuk dievaluasi.'),
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: recs.length,
                    itemBuilder: (context, index) {
                      final rec = recs[index];
                      final mlRes = _mlPredictions[rec.program.id];
                      final mlErr = _mlErrors[rec.program.id];
                      final isMlLoading = _loadingIds.contains(rec.program.id);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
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
                                          '${rec.program.code} • ${rec.program.category}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          rec.program.name,
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(
                                    label: rec.isEligible
                                        ? 'Direkomendasikan (${rec.matchScore}%)'
                                        : 'Belum Memenuhi Syarat',
                                    type: rec.isEligible ? BadgeType.success : BadgeType.danger,
                                  ),
                                ],
                              ),
                              const Divider(height: 24),
                              if (rec.matchedReasons.isNotEmpty) ...[
                                const Text('Kriteria yang Terpenuhi:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.success)),
                                const SizedBox(height: 4),
                                ...rec.matchedReasons.map((r) => Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text('✓ $r', style: const TextStyle(fontSize: 12)),
                                    )),
                              ],
                              if (rec.unmetReasons.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text('Alasan Tidak Memenuhi Syarat:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.danger)),
                                const SizedBox(height: 4),
                                ...rec.unmetReasons.map((r) => Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text('✕ $r', style: const TextStyle(fontSize: 12, color: AppColors.danger)),
                                    )),
                              ],
                              if (mlRes != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.purpleLight,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.purple.withValues(alpha: 0.3)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '🤖 Prediksi ML (${mlRes.algorithm}): ${mlRes.isEligible ? "Berpeluang Layak" : "Risiko Tidak Layak"} — ${(mlRes.eligibilityProbability * 100).toStringAsFixed(1)}%',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.purple),
                                      ),
                                      if (mlRes.keyFactors.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text('Faktor: ${mlRes.keyFactors.join(" • ")}', style: const TextStyle(fontSize: 12)),
                                      ],
                                      if (mlRes.datasetNote.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(mlRes.datasetNote, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              if (mlErr != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  'Layanan ML tidak aktif / tidak terjangkau ($mlErr). Jalankan ml_service/app.py untuk inferensi ML.',
                                  style: const TextStyle(fontSize: 11, color: AppColors.warning),
                                ),
                              ],
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  CustomButton(
                                    label: 'Analisis Peluang (ML)',
                                    variant: ButtonVariant.outline,
                                    icon: Icons.analytics_outlined,
                                    isLoading: isMlLoading,
                                    onPressed: () => _runMlPrediction(student, rec),
                                  ),
                                  CustomButton(
                                    label: 'Detail Program',
                                    variant: ButtonVariant.secondary,
                                    onPressed: () => context.go('/scholarship-detail/${rec.program.id}'),
                                  ),
                                  if (rec.isEligible && rec.program.isOpen)
                                    CustomButton(
                                      label: 'Daftar Sekarang →',
                                      onPressed: () => context.go('/application?scholarshipId=${rec.program.id}'),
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
