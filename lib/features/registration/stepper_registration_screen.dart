import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/status_badge.dart';
import '../../shared/widgets/app_toast.dart';
import '../../services/supabase_service.dart';
import '../../models/scholarship.dart';
import '../../models/registration.dart';
import '../../models/vault_document.dart';
import '../auth/auth_controller.dart';
import '../dashboard/student_dashboard_screen.dart';
import '../documents/document_vault_screen.dart';
import '../scholarships/scholarship_detail_screen.dart';

class UploadItem {
  final RequiredDocument doc;
  PlatformFile? file;
  VaultDocument? vaultDoc;

  UploadItem({
    required this.doc,
    this.file,
    this.vaultDoc,
  });

  bool get hasAttachment => file != null || vaultDoc != null;
}

class StepperRegistrationScreen extends ConsumerStatefulWidget {
  final String? scholarshipId;

  const StepperRegistrationScreen({super.key, this.scholarshipId});

  @override
  ConsumerState<StepperRegistrationScreen> createState() =>
      _StepperRegistrationScreenState();
}

class _StepperRegistrationScreenState
    extends ConsumerState<StepperRegistrationScreen> {
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _step3Key = GlobalKey<FormState>();

  int _currentStep = 0;
  bool _isSubmitting = false;
  String? _generatedRegNumber;

  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  String _selectedGender = 'Laki-laki';

  final _facultyController = TextEditingController();
  final _studyProgramController = TextEditingController();
  final _semesterController = TextEditingController();
  final _gpaController = TextEditingController();
  final _achievementsController = TextEditingController();
  final _organizationController = TextEditingController();

  final _parentIncomeController = TextEditingController();
  final _dependentsController = TextEditingController();
  final _economicConditionController = TextEditingController();

  final Map<String, UploadItem> _documentUploads = {};
  bool _integrityAgreed = false;

  @override
  void initState() {
    super.initState();
    _populateInitialStudentData();
  }

  void _populateInitialStudentData() {
    final authState = ref.read(authProvider);
    final student = authState.student;
    final user = authState.user;

    _nameController.text = user?.fullName ?? '';
    _emailController.text = SupabaseService.instance.currentAuthUser?.email ?? '';
    _nimController.text = student?.nim ?? '';
    _selectedGender = student?.gender ?? 'Laki-laki';
    _facultyController.text = student?.faculty ?? 'Teknologi Informasi';
    _studyProgramController.text = student?.studyProgram ?? 'Teknik Informatika';
    _semesterController.text = '${student?.semester ?? 3}';
    _gpaController.text = '${student?.gpa ?? 3.50}';
    _phoneController.text = student?.phone ?? '';
    _addressController.text = student?.address ?? '';
    _parentIncomeController.text = '${student?.parentIncome.toInt() ?? 3000000}';
    _dependentsController.text = '${student?.dependentsCount ?? 2}';
    _economicConditionController.text =
        student?.economicCondition ?? 'Membutuhkan bantuan pendidikan';
    _achievementsController.text = student?.achievements ?? '';
    _organizationController.text = student?.organization ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _facultyController.dispose();
    _studyProgramController.dispose();
    _semesterController.dispose();
    _gpaController.dispose();
    _achievementsController.dispose();
    _organizationController.dispose();
    _parentIncomeController.dispose();
    _dependentsController.dispose();
    _economicConditionController.dispose();
    super.dispose();
  }

  void _setupDocs(ScholarshipProgram prog) {
    if (_documentUploads.isEmpty) {
      for (final doc in prog.requiredDocuments) {
        _documentUploads[doc.id] = UploadItem(doc: doc);
      }
    }
  }

  Future<void> _pickFile(RequiredDocument doc) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.size > 5 * 1024 * 1024) {
          if (mounted) AppToast.show(context, 'Ukuran file melebihi 5 MB', type: ToastType.error);
          return;
        }

        setState(() {
          _documentUploads[doc.id] = UploadItem(doc: doc, file: file);
        });
        if (mounted) AppToast.show(context, 'Berkas "${file.name}" terpilih', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) AppToast.show(context, 'Gagal memilih file: $e', type: ToastType.error);
    }
  }

  void _attachFromVault(RequiredDocument doc, VaultDocument vaultDoc) {
    setState(() {
      _documentUploads[doc.id] = UploadItem(doc: doc, vaultDoc: vaultDoc);
    });
    AppToast.show(
      context,
      'Menggunakan berkas "${vaultDoc.originalFilename}" dari Arsip Pribadi.',
      type: ToastType.success,
    );
  }

  void _handleNextStep() {
    if (_currentStep == 0 && !(_step1Key.currentState?.validate() ?? false)) return;
    if (_currentStep == 1 && !(_step2Key.currentState?.validate() ?? false)) return;
    if (_currentStep == 2 && !(_step3Key.currentState?.validate() ?? false)) return;
    setState(() => _currentStep += 1);
  }

  Future<void> _submitApplication(ScholarshipProgram prog) async {
    if (!prog.isOpen) {
      AppToast.show(context, 'Maaf, pendaftaran program beasiswa ini telah ditutup atau melewati tenggat.', type: ToastType.error);
      return;
    }

    if (!_integrityAgreed) {
      AppToast.show(context, 'Harap centang persetujuan keabsahan data terlebih dahulu.', type: ToastType.warning);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final authState = ref.read(authProvider);
      final user = authState.user;

      if (authState.isDemoMode || !SupabaseService.instance.isInitialized) {
        final year = DateTime.now().year;
        final randomDigits = 1000 + (DateTime.now().millisecondsSinceEpoch % 9000);
        setState(() {
          _isSubmitting = false;
          _generatedRegNumber = 'EDUG/$year/$randomDigits';
          _currentStep = 5;
        });
        if (mounted) {
          AppToast.show(context, 'Simulasi pendaftaran berhasil dicatat (Mode Demo Lokal).', type: ToastType.info);
        }
        return;
      }

      if (user == null) {
        throw Exception('Silakan login terlebih dahulu.');
      }

      // 1. Simpan/perbarui data profil mahasiswa di public.students (termasuk user baru Google OAuth)
      final updatedStudent = await SupabaseService.instance.upsertStudentProfile(
        profileId: user.id,
        fullName: _nameController.text.trim(),
        data: {
          'nim': _nimController.text.trim(),
          'faculty': _facultyController.text.trim(),
          'study_program': _studyProgramController.text.trim(),
          'semester': int.tryParse(_semesterController.text.trim()) ?? 1,
          'gpa': double.tryParse(_gpaController.text.replaceAll(',', '.').trim()) ?? 0.0,
          'phone': _phoneController.text.trim(),
          'gender': _selectedGender,
          'address': _addressController.text.trim(),
          'parent_income': double.tryParse(_parentIncomeController.text.trim()) ?? 0.0,
          'dependents_count': int.tryParse(_dependentsController.text.trim()) ?? 1,
          'economic_condition': _economicConditionController.text.trim(),
          'achievements': _achievementsController.text.trim(),
          'organization': _organizationController.text.trim(),
        },
      );
      ref.read(authProvider.notifier).updateLocalStudent(updatedStudent);

      // 2. Submit pendaftaran ke public.registrations (menegakkan anti-duplicate constraint!)
      final Registration reg = await SupabaseService.instance.submitRegistration(
        studentId: updatedStudent.id,
        scholarshipProgramId: prog.id,
      );

      // 3. Unggah dokumen terpilih atau lampirkan dari Arsip Vault
      for (final item in _documentUploads.values) {
        if (item.file != null && item.file!.bytes != null) {
          final ext = (item.file!.extension ?? '').toLowerCase();
          final mime = ext == 'pdf' ? 'application/pdf' : (ext == 'png' ? 'image/png' : 'image/jpeg');
          await SupabaseService.instance.uploadDocument(
            registrationId: reg.id,
            requiredDocId: item.doc.id,
            userAuthId: user.id,
            fileName: item.file!.name,
            fileBytes: item.file!.bytes!,
            mimeType: mime,
          );
        } else if (item.vaultDoc != null) {
          await SupabaseService.instance.attachVaultDocumentToRegistration(
            registrationId: reg.id,
            requiredDocId: item.doc.id,
            vaultDoc: item.vaultDoc!,
          );
        }
      }

      ref.invalidate(studentActiveRegistrationProvider);

      setState(() {
        _isSubmitting = false;
        _generatedRegNumber = reg.registrationNumber;
        _currentStep = 5;
      });

      if (mounted) {
        AppToast.show(context, 'Pendaftaran beasiswa resmi tersimpan di Supabase!', type: ToastType.success);
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      if (mounted) {
        AppToast.show(context, e.toString().replaceAll('Exception: ', ''), type: ToastType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final progId = widget.scholarshipId ?? '';
    final progAsync = ref.watch(scholarshipDetailProvider(progId));
    final vaultAsync = ref.watch(vaultDocumentsProvider);
    final vaultDocs = vaultAsync.valueOrNull ?? [];

    return ResponsiveLayout(
      currentRoute: '/scholarships',
      user: user,
      title: 'Formulir Pendaftaran Beasiswa',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: progAsync.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())),
        error: (err, _) => Center(child: Text('Gagal memuat beasiswa: $err')),
        data: (prog) {
          if (prog == null) {
            return const Center(child: Text('Program beasiswa tidak ditemukan.'));
          }

          _setupDocs(prog);

          return SingleChildScrollView(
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(prog.code, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                              Text(prog.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.navyDark)),
                              Text(
                                'Batas: ${AppFormatters.date(prog.registrationDeadline)}',
                                style: TextStyle(fontSize: 12, color: prog.isExpired ? AppColors.danger : AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(label: prog.category, type: BadgeType.purple),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Stepper(
                      currentStep: _currentStep,
                      physics: const ClampingScrollPhysics(),
                      onStepTapped: (step) {
                        if (step < _currentStep && _currentStep < 5) {
                          setState(() => _currentStep = step);
                        }
                      },
                      controlsBuilder: (context, details) {
                        if (_currentStep == 5) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Row(
                              children: [
                                Expanded(
                                  child: CustomButton(
                                    label: 'Cek Kelengkapan Dokumen →',
                                    variant: ButtonVariant.outline,
                                    onPressed: () => context.go('/documents'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: CustomButton(
                                    label: 'Ke Dashboard Mahasiswa →',
                                    onPressed: () => context.go('/student-dashboard'),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: Row(
                            children: [
                              if (_currentStep < 4)
                                Expanded(
                                  child: CustomButton(
                                    label: 'Lanjutkan ke Langkah Berikutnya →',
                                    onPressed: _handleNextStep,
                                  ),
                                )
                              else if (_currentStep == 4)
                                Expanded(
                                  child: CustomButton(
                                    label: 'Submit Final Pendaftaran',
                                    isLoading: _isSubmitting,
                                    onPressed: () => _submitApplication(prog),
                                  ),
                                ),
                              if (_currentStep > 0 && _currentStep < 5) ...[
                                const SizedBox(width: 12),
                                CustomButton(
                                  label: 'Kembali',
                                  variant: ButtonVariant.secondary,
                                  onPressed: () => setState(() => _currentStep -= 1),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                      steps: [
                        Step(
                          title: const Text('Data Pribadi'),
                          isActive: _currentStep >= 0,
                          state: _currentStep > 0 ? StepState.complete : StepState.indexed,
                          content: Form(
                            key: _step1Key,
                            child: Column(
                              children: [
                                CustomTextField(label: 'Nama Lengkap', controller: _nameController, validator: AppValidators.requiredField, isRequired: true),
                                const SizedBox(height: 12),
                                CustomTextField(label: 'NIM', controller: _nimController, validator: AppValidators.nim, isRequired: true),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  value: _selectedGender,
                                  decoration: const InputDecoration(labelText: 'Jenis Kelamin'),
                                  items: const [
                                    DropdownMenuItem(value: 'Laki-laki', child: Text('Laki-laki')),
                                    DropdownMenuItem(value: 'Perempuan', child: Text('Perempuan')),
                                  ],
                                  onChanged: (v) => setState(() => _selectedGender = v ?? 'Laki-laki'),
                                ),
                                const SizedBox(height: 12),
                                CustomTextField(label: 'Nomor WhatsApp / HP', controller: _phoneController, validator: AppValidators.requiredField, isRequired: true),
                                const SizedBox(height: 12),
                                CustomTextField(label: 'Alamat Tinggal', controller: _addressController, validator: AppValidators.requiredField, maxLines: 2, isRequired: true),
                              ],
                            ),
                          ),
                        ),
                        Step(
                          title: const Text('Data Akademik'),
                          isActive: _currentStep >= 1,
                          state: _currentStep > 1 ? StepState.complete : StepState.indexed,
                          content: Form(
                            key: _step2Key,
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: CustomTextField(label: 'Fakultas', controller: _facultyController, validator: AppValidators.requiredField, isRequired: true)),
                                    const SizedBox(width: 12),
                                    Expanded(child: CustomTextField(label: 'Program Studi', controller: _studyProgramController, validator: AppValidators.requiredField, isRequired: true)),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(child: CustomTextField(label: 'Semester', controller: _semesterController, keyboardType: TextInputType.number, validator: AppValidators.requiredField, isRequired: true)),
                                    const SizedBox(width: 12),
                                    Expanded(child: CustomTextField(label: 'IPK', controller: _gpaController, keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: AppValidators.gpa, isRequired: true)),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                CustomTextField(label: 'Prestasi & Penghargaan (Opsional)', controller: _achievementsController, maxLines: 2),
                                const SizedBox(height: 12),
                                CustomTextField(label: 'Keaktifan Organisasi (Opsional)', controller: _organizationController, maxLines: 2),
                              ],
                            ),
                          ),
                        ),
                        Step(
                          title: const Text('Kondisi Ekonomi'),
                          isActive: _currentStep >= 2,
                          state: _currentStep > 2 ? StepState.complete : StepState.indexed,
                          content: Form(
                            key: _step3Key,
                            child: Column(
                              children: [
                                CustomTextField(
                                  label: 'Penghasilan Gabungan Orang Tua (Rp/Bulan)',
                                  controller: _parentIncomeController,
                                  keyboardType: TextInputType.number,
                                  validator: AppValidators.requiredField,
                                  isRequired: true,
                                ),
                                const SizedBox(height: 12),
                                CustomTextField(
                                  label: 'Jumlah Tanggungan Keluarga (Orang)',
                                  controller: _dependentsController,
                                  keyboardType: TextInputType.number,
                                  validator: AppValidators.requiredField,
                                  isRequired: true,
                                ),
                                const SizedBox(height: 12),
                                CustomTextField(
                                  label: 'Uraian Kondisi Ekonomi Keluarga',
                                  controller: _economicConditionController,
                                  maxLines: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Step(
                          title: const Text('Unggah Berkas'),
                          isActive: _currentStep >= 3,
                          state: _currentStep > 3 ? StepState.complete : StepState.indexed,
                          content: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Unggah dokumen sesuai persyaratan program (PDF, JPG, PNG maks 5 MB) atau gunakan langsung dari Arsip Berkas Anda.',
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 14),
                              ...prog.requiredDocuments.map((doc) {
                                final item = _documentUploads[doc.id];
                                final hasFile = item?.hasAttachment ?? false;
                                final vaultMatch = vaultDocs.where((v) => v.docCode == doc.docCode).toList();

                                final attachmentLabel = item?.file != null
                                    ? 'Terpilih: ${item!.file!.name} (${AppFormatters.fileSize(item.file!.size)})'
                                    : (item?.vaultDoc != null
                                        ? 'Dari Arsip: ${item!.vaultDoc!.originalFilename}'
                                        : (doc.description ?? 'Belum ada berkas dipilih'));

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: hasFile ? AppColors.success : AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            hasFile ? Icons.check_circle : Icons.upload_file_outlined,
                                            color: hasFile ? AppColors.success : AppColors.primary,
                                            size: 22,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${doc.documentName} ${doc.isRequired ? "(Wajib)" : "(Opsional)"}',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                ),
                                                Text(
                                                  attachmentLabel,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: hasFile ? AppColors.success : AppColors.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          CustomButton(
                                            label: hasFile ? 'Ganti Berkas' : 'Pilih Berkas',
                                            variant: hasFile ? ButtonVariant.outline : ButtonVariant.primary,
                                            onPressed: () => _pickFile(doc),
                                          ),
                                          if (vaultMatch.isNotEmpty)
                                            CustomButton(
                                              label: 'Pakai dari Arsip',
                                              variant: ButtonVariant.secondary,
                                              icon: Icons.folder_shared_outlined,
                                              onPressed: () => _attachFromVault(doc, vaultMatch.first),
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
                        Step(
                          title: const Text('Review & Konfirmasi'),
                          isActive: _currentStep >= 4,
                          state: _currentStep > 4 ? StepState.complete : StepState.indexed,
                          content: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Ringkasan Pendaftaran:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              const SizedBox(height: 8),
                              Text('Nama: ${_nameController.text}'),
                              Text('NIM: ${_nimController.text}'),
                              Text('Fakultas / Prodi: ${_facultyController.text} / ${_studyProgramController.text}'),
                              Text('IPK: ${_gpaController.text} • Semester: ${_semesterController.text}'),
                              Text('Dokumen Terlampir: ${_documentUploads.values.where((d) => d.hasAttachment).length} dari ${prog.requiredDocuments.length} berkas'),
                              const Divider(height: 24),
                              CheckboxListTile(
                                value: _integrityAgreed,
                                activeColor: AppColors.primary,
                                title: const Text(
                                  'Saya menyatakan bahwa seluruh data dan berkas yang saya lampirkan adalah benar, sah, dan dapat dipertanggungjawabkan.',
                                  style: TextStyle(fontSize: 12),
                                ),
                                onChanged: (val) => setState(() => _integrityAgreed = val ?? false),
                                controlAffinity: ListTileControlAffinity.leading,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                        Step(
                          title: const Text('Selesai'),
                          isActive: _currentStep >= 5,
                          state: StepState.complete,
                          content: Column(
                            children: [
                              const Icon(Icons.check_circle, color: AppColors.success, size: 54),
                              const SizedBox(height: 12),
                              const Text(
                                'Pendaftaran Berhasil Diajukan!',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.navyDark),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Nomor Registrasi Resmi: ${_generatedRegNumber ?? "-"}',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Anda dapat memantau kelengkapan berkas, status verifikasi, dan catatan revisi di menu Dokumen Saya.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
