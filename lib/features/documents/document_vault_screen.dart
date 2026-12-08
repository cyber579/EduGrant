import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/vault_document.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/app_toast.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../auth/auth_controller.dart';

final vaultDocumentsProvider = FutureProvider.autoDispose<List<VaultDocument>>((ref) async {
  final authState = ref.watch(authProvider);
  final student = authState.student;
  if (student == null) {
    return [];
  }
  if (!SupabaseService.instance.isInitialized) {
    final ok = await SupabaseService.instance.ensureInitialized();
    if (!ok) {
      throw Exception('Tidak dapat terhubung ke server Supabase.');
    }
  }
  return await SupabaseService.instance.listVaultDocuments(student.id);
});

class DocumentVaultScreen extends ConsumerStatefulWidget {
  const DocumentVaultScreen({super.key});

  @override
  ConsumerState<DocumentVaultScreen> createState() => _DocumentVaultScreenState();
}

class _DocumentVaultScreenState extends ConsumerState<DocumentVaultScreen> {
  String? _uploadingCode;

  static const List<Map<String, String>> _vaultTemplates = [
    {'code': 'doc-ktm', 'name': 'Kartu Tanda Mahasiswa (KTM)'},
    {'code': 'doc-ktp', 'name': 'Kartu Tanda Penduduk (KTP)'},
    {'code': 'doc-transkrip', 'name': 'Transkrip Nilai Akademik'},
    {'code': 'doc-cv', 'name': 'Curriculum Vitae (CV)'},
    {'code': 'doc-kk', 'name': 'Kartu Keluarga (KK)'},
  ];

  Future<void> _uploadToVault(String docCode, String docName) async {
    final authState = ref.read(authProvider);
    final student = authState.student;
    final user = authState.user;

    if (student == null || user == null) {
      AppToast.show(context, 'Lengkapi profil akademik mahasiswa terlebih dahulu.', type: ToastType.warning);
      return;
    }
    if (!SupabaseService.instance.isInitialized) {
      AppToast.show(context, 'Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda.', type: ToastType.error);
      return;
    }

    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;

    final file = picked.files.first;
    final ext = (file.extension ?? '').toLowerCase();
    final mime = ext == 'pdf' ? 'application/pdf' : (ext == 'png' ? 'image/png' : 'image/jpeg');

    setState(() => _uploadingCode = docCode);
    try {
      await SupabaseService.instance.uploadVaultDocument(
        studentId: student.id,
        userAuthId: user.id,
        docCode: docCode,
        documentName: docName,
        fileName: file.name,
        fileBytes: file.bytes!,
        mimeType: mime,
      );
      ref.invalidate(vaultDocumentsProvider);
      if (mounted) {
        AppToast.show(context, '$docName disimpan ke Arsip Berkas pribadi.', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) AppToast.show(context, 'Gagal menyimpan ke arsip: $e', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _uploadingCode = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final vaultAsync = ref.watch(vaultDocumentsProvider);

    return ResponsiveLayout(
      currentRoute: '/document-vault',
      user: user,
      title: 'Arsip Berkas Pribadi (Reusable Vault)',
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
                child: Row(
                  children: const [
                    Icon(Icons.folder_shared_outlined, color: AppColors.primary, size: 28),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Arsip Dokumen Siap Pakai Ulang', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          SizedBox(height: 2),
                          Text(
                            'Simpan KTM, KTP, CV, atau Transkrip sekali saja di Storage privat Anda agar dapat langsung dilampirkan saat mendaftar program beasiswa.',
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
            vaultAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('Error: $err'),
              data: (vaultDocs) {
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _vaultTemplates.length,
                  itemBuilder: (context, index) {
                    final tpl = _vaultTemplates[index];
                    final code = tpl['code']!;
                    final name = tpl['name']!;
                    final existing = vaultDocs.where((v) => v.docCode == code).toList();
                    final doc = existing.isNotEmpty ? existing.first : null;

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
                                  Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  const SizedBox(height: 2),
                                  Text(
                                    doc != null
                                        ? '${doc.originalFilename} (${AppFormatters.fileSize(doc.fileSizeBytes)})'
                                        : 'Belum tersimpan di arsip',
                                    style: TextStyle(fontSize: 12, color: doc != null ? AppColors.success : AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                if (doc != null)
                                  IconButton(
                                    icon: const Icon(Icons.open_in_new, size: 20, color: AppColors.primary),
                                    tooltip: 'Buka Berkas',
                                    onPressed: () async {
                                      final url = await SupabaseService.instance.getSignedUrl(doc.storagePath);
                                      if (url != null) {
                                        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                                      }
                                    },
                                  ),
                                CustomButton(
                                  label: doc != null ? 'Perbarui' : 'Simpan ke Arsip',
                                  variant: doc != null ? ButtonVariant.outline : ButtonVariant.primary,
                                  isLoading: _uploadingCode == code,
                                  onPressed: () => _uploadToVault(code, name),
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
