import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/app_toast.dart';
import '../../services/supabase_service.dart';
import '../../services/ai_service.dart';
import '../../models/registration.dart';
import '../../models/document.dart';
import '../auth/auth_controller.dart';
import '../dashboard/admin_dashboard_screen.dart';

final adminRegistrationsProvider = FutureProvider.autoDispose<List<Registration>>((ref) async {
  ref.watch(authProvider);
  if (!SupabaseService.instance.isInitialized) {
    final ok = await SupabaseService.instance.ensureInitialized();
    if (!ok) {
      throw Exception('Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda.');
    }
  }
  return await SupabaseService.instance.listRegistrations();
});

class AdminDocumentVerificationScreen extends ConsumerStatefulWidget {
  const AdminDocumentVerificationScreen({super.key});

  @override
  ConsumerState<AdminDocumentVerificationScreen> createState() =>
      _AdminDocumentVerificationScreenState();
}

class _AdminDocumentVerificationScreenState
    extends ConsumerState<AdminDocumentVerificationScreen> {
  String _selectedStatusFilter = 'Semua';
  String? _aiLoadingDocId;

  Future<void> _handleAccept(UploadedDocument doc) async {
    final user = ref.read(authProvider).user;
    if (user == null || !SupabaseService.instance.isInitialized) return;

    try {
      await SupabaseService.instance.verifyDocument(
        uploadedDocId: doc.id,
        decision: 'verified',
        notes: 'Dokumen sah dan terverifikasi oleh ${user.fullName}.',
        reviewerProfileId: user.id,
      );

      ref.invalidate(adminRegistrationsProvider);
      ref.invalidate(adminStatsProvider);
      if (mounted) {
        AppToast.show(context, 'Dokumen berhasil diverifikasi (Diterima).', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, 'Gagal memverifikasi dokumen: $e', type: ToastType.error);
      }
    }
  }

  void _showRevisionDialog(UploadedDocument doc) {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Minta Perbaikan Dokumen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dokumen: ${doc.requiredDocument?.documentName ?? doc.originalFilename}'),
            const SizedBox(height: 12),
            CustomTextField(
              label: 'Catatan Perbaikan Resmi untuk Mahasiswa',
              hint: 'Contoh: Scan dokumen buram atau terpotong pada bagian tanda tangan...',
              controller: notesController,
              maxLines: 3,
              isRequired: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () async {
              final notes = notesController.text.trim();
              if (notes.isEmpty) {
                AppToast.show(dialogContext, 'Catatan perbaikan wajib diisi', type: ToastType.warning);
                return;
              }

              final user = ref.read(authProvider).user;
              if (user == null) return;
              Navigator.pop(dialogContext);

              try {
                await SupabaseService.instance.verifyDocument(
                  uploadedDocId: doc.id,
                  decision: 'revision_required',
                  notes: notes,
                  reviewerProfileId: user.id,
                );

                ref.invalidate(adminRegistrationsProvider);
                ref.invalidate(adminStatsProvider);
                if (mounted) {
                  AppToast.show(context, 'Status diubah: Dokumen Perlu Perbaikan.', type: ToastType.warning);
                }
              } catch (e) {
                if (mounted) {
                  AppToast.show(context, 'Gagal meminta revisi: $e', type: ToastType.error);
                }
              }
            },
            child: const Text('Kirim Catatan Revisi', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _previewDocument(UploadedDocument doc) async {
    final signedUrl = await SupabaseService.instance.getSignedUrl(doc.storagePath);
    if (!mounted) return;
    final isImage = doc.mimeType.startsWith('image/');

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(doc.originalFilename, style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ukuran: ${AppFormatters.fileSize(doc.fileSizeBytes)}'),
              Text('Diunggah: ${AppFormatters.dateTime(doc.uploadedAt)}'),
              const SizedBox(height: 12),
              StatusBadge.fromStatus(doc.status),
              const SizedBox(height: 14),
              if (signedUrl != null && isImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    signedUrl,
                    height: 240,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text('Pratinjau gambar gagal dimuat.'),
                  ),
                ),
              if (signedUrl != null) ...[
                const SizedBox(height: 12),
                CustomButton(
                  label: '🔗 Buka Berkas Asli (Signed URL)',
                  variant: ButtonVariant.outline,
                  onPressed: () async {
                    await launchUrl(Uri.parse(signedUrl), mode: LaunchMode.externalApplication);
                  },
                ),
              ] else
                const Text(
                  'Signed URL tidak tersedia.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _analyzeWithAi(UploadedDocument doc) async {
    setState(() => _aiLoadingDocId = doc.id);
    try {
      final result = await AiService.instance.analyzeDocument(
        storagePath: doc.storagePath,
        expectedDocumentName: doc.requiredDocument?.documentName ?? doc.originalFilename,
        mimeType: doc.mimeType,
        fileName: doc.originalFilename,
      );
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('🤖 Analisis Pendukung AI (Admin)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Jenis Terdeteksi: ${result.detectedDocumentType}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text('Ringkasan: ${result.summary}'),
                if (result.completenessHints.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Temuan Kelengkapan:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ...result.completenessHints.map((h) => Text('• $h', style: const TextStyle(fontSize: 12))),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(result.disclaimer, style: const TextStyle(fontSize: 11, color: AppColors.warning)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Tutup')),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        AppToast.show(context, e.toString().replaceAll('Exception: ', ''), type: ToastType.warning);
      }
    } finally {
      if (mounted) setState(() => _aiLoadingDocId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final regsAsync = ref.watch(adminRegistrationsProvider);

    return ResponsiveLayout(
      currentRoute: '/admin-documents',
      user: user,
      title: 'Meja Verifikasi Berkas Administrasi',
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      'Semua',
                      'Menunggu Verifikasi',
                      'Perlu Perbaikan',
                      'Terverifikasi',
                    ].map((status) {
                      final isSelected = _selectedStatusFilter == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(status),
                          selected: isSelected,
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                            fontSize: 13,
                          ),
                          onSelected: (_) => setState(() => _selectedStatusFilter = status),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            regsAsync.when(
              loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
              error: (err, _) => Center(child: Text('Gagal memuat pendaftaran: $err')),
              data: (registrations) {
                if (registrations.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text('Tidak ada berkas yang masuk dalam antrean verifikasi.'),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: registrations.length,
                  itemBuilder: (context, rIndex) {
                    final reg = registrations[rIndex];
                    var docs = reg.uploadedDocuments;

                    if (_selectedStatusFilter == 'Menunggu Verifikasi') {
                      docs = docs.where((d) => d.isPending).toList();
                    } else if (_selectedStatusFilter == 'Perlu Perbaikan') {
                      docs = docs.where((d) => d.isRevisionRequired).toList();
                    } else if (_selectedStatusFilter == 'Terverifikasi') {
                      docs = docs.where((d) => d.isVerified).toList();
                    }

                    if (docs.isEmpty) return const SizedBox.shrink();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 20),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: AppColors.primaryLight,
                                      child: Text(
                                        reg.student?.profile?.fullName.isNotEmpty == true
                                            ? reg.student!.profile!.fullName[0].toUpperCase()
                                            : 'M',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          reg.student?.profile?.fullName ?? 'Mahasiswa Pendaftar',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        ),
                                        Text(
                                          'NIM: ${reg.student?.nim ?? "-"} • ${reg.scholarshipProgram?.name ?? ""}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                StatusBadge.fromStatus(reg.status),
                              ],
                            ),
                            const Divider(height: 24),
                            ...docs.map((d) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            d.requiredDocument?.documentName ?? d.originalFilename,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                        ),
                                        StatusBadge.fromStatus(d.status),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Berkas: ${d.originalFilename} • ${AppFormatters.fileSize(d.fileSizeBytes)} • Diunggah: ${AppFormatters.dateTime(d.uploadedAt)}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                    ),
                                    if (d.adminNotes != null && d.adminNotes!.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text('Catatan: ${d.adminNotes}', style: const TextStyle(fontSize: 12, color: AppColors.warning)),
                                    ],
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        CustomButton(
                                          label: 'Pratinjau',
                                          variant: ButtonVariant.outline,
                                          icon: Icons.visibility_outlined,
                                          onPressed: () => _previewDocument(d),
                                        ),
                                        CustomButton(
                                          label: 'Analisis AI',
                                          variant: ButtonVariant.secondary,
                                          icon: Icons.auto_awesome,
                                          isLoading: _aiLoadingDocId == d.id,
                                          onPressed: () => _analyzeWithAi(d),
                                        ),
                                        CustomButton(
                                          label: '✓ Terima',
                                          variant: ButtonVariant.primary,
                                          onPressed: () => _handleAccept(d),
                                        ),
                                        CustomButton(
                                          label: '⚠️ Perlu Perbaikan',
                                          variant: ButtonVariant.secondary,
                                          onPressed: () => _showRevisionDialog(d),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }),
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
