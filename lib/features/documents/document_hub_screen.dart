import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/document.dart';
import '../../models/scholarship.dart';
import '../../services/ai_service.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_controller.dart';
import '../dashboard/student_dashboard_screen.dart';
import 'document_completeness_checker.dart';

class DocumentHubScreen extends ConsumerStatefulWidget {
  const DocumentHubScreen({super.key});

  @override
  ConsumerState<DocumentHubScreen> createState() => _DocumentHubScreenState();
}

class _DocumentHubScreenState extends ConsumerState<DocumentHubScreen> {
  String? _uploadingReqId;
  String? _aiLoadingDocId;

  Future<void> _handleUploadOrReupload(
    String registrationId,
    RequiredDocument reqDoc,
  ) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) {
        if (mounted) AppToast.show(context, 'Gagal membaca byte berkas.', type: ToastType.error);
        return;
      }

      if (file.size > reqDoc.maxFileSizeKb * 1024) {
        if (mounted) {
          AppToast.show(
            context,
            'Ukuran file melebihi batas ${(reqDoc.maxFileSizeKb / 1024).toStringAsFixed(1)} MB.',
            type: ToastType.error,
          );
        }
        return;
      }

      if (!SupabaseService.instance.isInitialized) {
        if (mounted) {
          AppToast.show(
            context,
            'Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda lalu coba lagi.',
            type: ToastType.error,
          );
        }
        return;
      }

      setState(() => _uploadingReqId = reqDoc.id);
      final user = ref.read(authProvider).user;
      final ext = (file.extension ?? '').toLowerCase();
      final mimeType = ext == 'pdf'
          ? 'application/pdf'
          : (ext == 'png' ? 'image/png' : 'image/jpeg');

      await SupabaseService.instance.uploadDocument(
        registrationId: registrationId,
        requiredDocId: reqDoc.id,
        userAuthId: user!.id,
        fileName: file.name,
        fileBytes: file.bytes!,
        mimeType: mimeType,
      );

      ref.invalidate(studentActiveRegistrationProvider);
      if (mounted) {
        AppToast.show(context, 'Berkas "${reqDoc.documentName}" berhasil diunggah!', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, 'Gagal mengunggah berkas: $e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _uploadingReqId = null);
    }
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
              const SizedBox(height: 10),
              StatusBadge.fromStatus(doc.status),
              const SizedBox(height: 14),
              if (signedUrl != null && isImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    signedUrl,
                    height: 220,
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
                    final uri = Uri.parse(signedUrl);
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
              ] else
                const Text(
                  'Signed URL hanya tersedia saat terhubung ke Supabase Storage privat.',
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

  Future<void> _runAiDocumentCheck(
    UploadedDocument doc,
    String expectedName,
  ) async {
    setState(() => _aiLoadingDocId = doc.id);
    try {
      final result = await AiService.instance.analyzeDocument(
        storagePath: doc.storagePath,
        expectedDocumentName: expectedName,
        mimeType: doc.mimeType,
        fileName: doc.originalFilename,
      );
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('🤖 Hasil Asisten Analisis Dokumen (AI)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Jenis Dokumen Terdeteksi: ${result.detectedDocumentType}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text('Ringkasan: ${result.summary}'),
                if (result.completenessHints.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Pemeriksaan Kelengkapan:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
    final user = ref.watch(authProvider).user;
    final regAsync = ref.watch(studentActiveRegistrationProvider);

    return ResponsiveLayout(
      currentRoute: '/documents',
      user: user,
      title: 'Dokumen Persyaratan & Cek Kelengkapan',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: regAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
          error: (err, _) => Center(child: Text('Gagal memuat dokumen: $err')),
          data: (reg) {
            if (reg == null) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text('Belum ada pendaftaran beasiswa aktif.'),
                      const SizedBox(height: 12),
                      CustomButton(
                        label: 'Pilih Program Beasiswa',
                        onPressed: () => context.go('/scholarships'),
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

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Automated Document Completeness Summary Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Pemeriksaan Kelengkapan Dokumen Otomatis',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            StatusBadge(
                              label: report.isAllRequiredVerified
                                  ? 'Lengkap & Terverifikasi'
                                  : (report.isAllRequiredUploaded
                                      ? 'Berkas Wajib Terunggah'
                                      : 'Kurang ${report.missingRequiredCount} Berkas Wajib'),
                              type: report.isAllRequiredVerified
                                  ? BadgeType.success
                                  : (report.isAllRequiredUploaded ? BadgeType.info : BadgeType.warning),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Dokumen Wajib Diunggah: ${report.uploadedRequired}/${report.totalRequired} • Terverifikasi Admin: ${report.verifiedRequired}/${report.totalRequired} • Opsional Diunggah: ${report.uploadedOptional}/${report.totalOptional}',
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: report.uploadCompletenessRatio,
                            minHeight: 8,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              report.isAllRequiredVerified ? AppColors.success : AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Catatan: Pemeriksaan kelengkapan membantu identifikasi berkas kurang. Keputusan verifikasi sah tetap berada di tangan Administrator.',
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                if (report.items.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Program beasiswa ini belum memiliki daftar persyaratan dokumen.'),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: report.items.length,
                    itemBuilder: (context, index) {
                      final item = report.items[index];
                      final req = item.requirement;
                      final up = item.uploaded;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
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
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                req.documentName,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            StatusBadge(
                                              label: req.isRequired ? 'Wajib' : 'Opsional',
                                              type: req.isRequired ? BadgeType.danger : BadgeType.neutral,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          up != null
                                              ? '${up.originalFilename} • ${AppFormatters.fileSize(up.fileSizeBytes)}'
                                              : (req.description ?? 'Belum ada berkas yang diunggah'),
                                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge.fromStatus(item.effectiveStatus),
                                ],
                              ),
                              if (item.isRevisionRequired && (up?.adminNotes ?? '').isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningLight,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    'Catatan Perbaikan Verifikator: ${up!.adminNotes!}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                                  ),
                                ),
                              ],
                              const Divider(height: 24),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                alignment: WrapAlignment.end,
                                children: [
                                  if (up != null) ...[
                                    CustomButton(
                                      label: 'Pratinjau',
                                      variant: ButtonVariant.outline,
                                      icon: Icons.visibility_outlined,
                                      onPressed: () => _previewDocument(up),
                                    ),
                                    CustomButton(
                                      label: 'Analisis AI',
                                      variant: ButtonVariant.secondary,
                                      icon: Icons.auto_awesome,
                                      isLoading: _aiLoadingDocId == up.id,
                                      onPressed: () => _runAiDocumentCheck(up, req.documentName),
                                    ),
                                  ],
                                  if (up == null || item.isRevisionRequired)
                                    CustomButton(
                                      label: item.isRevisionRequired ? 'Unggah Ulang Perbaikan' : 'Unggah Berkas',
                                      icon: Icons.upload_file_outlined,
                                      isLoading: _uploadingReqId == req.id,
                                      onPressed: () => _handleUploadOrReupload(reg.id, req),
                                    ),
                                ],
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
      ),
    );
  }
}
