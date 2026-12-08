import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../services/supabase_service.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/custom_button.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../../shared/widgets/app_toast.dart';
import '../auth/auth_controller.dart';
import 'scholarship_list_screen.dart';
import 'scholarship_detail_screen.dart';

class _DocTemplateOption {
  final String docCode;
  final String name;
  final String description;
  bool selected;
  bool isRequired;

  _DocTemplateOption({
    required this.docCode,
    required this.name,
    required this.description,
    this.selected = false,
    this.isRequired = true,
  });
}

class AdminScholarshipFormScreen extends ConsumerStatefulWidget {
  final String? scholarshipId;

  const AdminScholarshipFormScreen({super.key, this.scholarshipId});

  @override
  ConsumerState<AdminScholarshipFormScreen> createState() =>
      _AdminScholarshipFormScreenState();
}

class _AdminScholarshipFormScreenState
    extends ConsumerState<AdminScholarshipFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _organizerCtrl = TextEditingController(text: 'Yayasan EduGrant Nusantara');
  final _quotaCtrl = TextEditingController(text: '25');
  final _periodCtrl = TextEditingController(text: 'Ganjil 2026/2027');
  final _coverageCtrl = TextEditingController(text: 'Biaya UKT Penuh + Uang Saku');
  final _descCtrl = TextEditingController();
  final _reqsCtrl = TextEditingController(
    text: 'Mahasiswa aktif S1/D4\nIPK minimal 3.25\nTidak sedang menerima beasiswa lain',
  );
  final _externalUrlCtrl = TextEditingController();

  final _weightIpkCtrl = TextEditingController(text: '35');
  final _weightPrestasiCtrl = TextEditingController(text: '30');
  final _weightEkonomiCtrl = TextEditingController(text: '20');
  final _weightKeaktifanCtrl = TextEditingController(text: '15');

  String _category = 'Akademik';
  String _status = 'published';
  String _programScope = 'internal';
  DateTime _startDate = DateTime.now();
  DateTime _deadlineDate = DateTime.now().add(const Duration(days: 30));
  bool _isSaving = false;
  bool _loadedExisting = false;

  late final List<_DocTemplateOption> _docOptions = [
    _DocTemplateOption(docCode: 'doc-ktm', name: 'Kartu Tanda Mahasiswa (KTM)', description: 'Scan KTM aktif', selected: true),
    _DocTemplateOption(docCode: 'doc-ktp', name: 'Kartu Tanda Penduduk (KTP)', description: 'Scan KTP resmi', selected: true),
    _DocTemplateOption(docCode: 'doc-transkrip', name: 'Transkrip Nilai Terakhir', description: 'Transkrip nilai akademik resmi', selected: true),
    _DocTemplateOption(docCode: 'doc-kk', name: 'Kartu Keluarga (KK)', description: 'Scan KK terbaru'),
    _DocTemplateOption(docCode: 'doc-penghasilan', name: 'Surat Penghasilan / SKTM', description: 'Slip gaji ortu / SKTM'),
    _DocTemplateOption(docCode: 'doc-sertifikat', name: 'Sertifikat Prestasi', description: 'Piagam lomba/kejuaraan (Opsional)', selected: true, isRequired: false),
    _DocTemplateOption(docCode: 'doc-rekomendasi', name: 'Surat Rekomendasi Dosen', description: 'Rekomendasi dosen wali', isRequired: false),
  ];

  bool get _isEdit => widget.scholarshipId != null && widget.scholarshipId!.isNotEmpty;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _organizerCtrl.dispose();
    _quotaCtrl.dispose();
    _periodCtrl.dispose();
    _coverageCtrl.dispose();
    _descCtrl.dispose();
    _reqsCtrl.dispose();
    _externalUrlCtrl.dispose();
    _weightIpkCtrl.dispose();
    _weightPrestasiCtrl.dispose();
    _weightEkonomiCtrl.dispose();
    _weightKeaktifanCtrl.dispose();
    super.dispose();
  }

  int get _totalWeight {
    final a = int.tryParse(_weightIpkCtrl.text) ?? 0;
    final b = int.tryParse(_weightPrestasiCtrl.text) ?? 0;
    final c = int.tryParse(_weightEkonomiCtrl.text) ?? 0;
    final d = int.tryParse(_weightKeaktifanCtrl.text) ?? 0;
    return a + b + c + d;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _deadlineDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _deadlineDate = picked;
        }
      });
    }
  }

  Future<void> _saveProgram() async {
    if (!_formKey.currentState!.validate()) return;
    if (_deadlineDate.isBefore(_startDate)) {
      AppToast.show(context, 'Tanggal deadline harus setelah tanggal pembukaan.', type: ToastType.error);
      return;
    }
    if (_totalWeight != 100) {
      AppToast.show(context, 'Total bobot kriteria harus tepat 100% (saat ini $_totalWeight%).', type: ToastType.error);
      return;
    }

    final selectedDocs = _docOptions.where((d) => d.selected).toList();
    if (selectedDocs.isEmpty) {
      AppToast.show(context, 'Pilih minimal 1 dokumen persyaratan.', type: ToastType.warning);
      return;
    }

    if (!SupabaseService.instance.isInitialized) {
      final ok = await SupabaseService.instance.ensureInitialized();
      if (!ok) {
        if (mounted) {
          AppToast.show(context, 'Tidak dapat terhubung ke server Supabase. Periksa koneksi internet Anda lalu coba lagi.', type: ToastType.error);
        }
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final programData = <String, dynamic>{
        'code': _codeCtrl.text.trim().toUpperCase(),
        'name': _nameCtrl.text.trim(),
        'category': _category,
        'organizer': _organizerCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'quota': int.tryParse(_quotaCtrl.text.trim()) ?? 20,
        'period': _periodCtrl.text.trim(),
        'registration_start': _startDate.toIso8601String().split('T').first,
        'registration_deadline': _deadlineDate.toIso8601String().split('T').first,
        'coverage': _coverageCtrl.text.trim(),
        'status': _status,
        'program_scope': _programScope,
        'external_url': _programScope == 'external' ? _externalUrlCtrl.text.trim() : null,
      };

      final requirements = _reqsCtrl.text
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final requiredDocs = selectedDocs
          .map((d) => {
                'doc_code': d.docCode,
                'document_name': d.name,
                'description': d.description,
                'is_required': d.isRequired,
              })
          .toList();

      final criteria = [
        {'code': 'IPK', 'name': 'Nilai IPK', 'weight': double.parse(_weightIpkCtrl.text)},
        {'code': 'PRESTASI', 'name': 'Prestasi & Karya', 'weight': double.parse(_weightPrestasiCtrl.text)},
        {'code': 'EKONOMI', 'name': 'Kondisi Ekonomi', 'weight': double.parse(_weightEkonomiCtrl.text)},
        {'code': 'KEAKTIFAN', 'name': 'Keaktifan & Dedikasi', 'weight': double.parse(_weightKeaktifanCtrl.text)},
      ];

      if (_isEdit) {
        await SupabaseService.instance.updateScholarship(
          id: widget.scholarshipId!,
          programData: programData,
          requirements: requirements,
          requiredDocs: requiredDocs,
          criteria: criteria,
        );
      } else {
        await SupabaseService.instance.createScholarship(
          programData: programData,
          requirements: requirements,
          requiredDocs: requiredDocs,
          criteria: criteria,
        );
      }

      ref.invalidate(scholarshipListProvider);
      if (_isEdit) ref.invalidate(scholarshipDetailProvider(widget.scholarshipId!));

      if (mounted) {
        AppToast.show(context, 'Program beasiswa berhasil disimpan!', type: ToastType.success);
        context.go('/admin-scholarships');
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(context, 'Gagal menyimpan: $e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    if (_isEdit && !_loadedExisting) {
      final progAsync = ref.watch(scholarshipDetailProvider(widget.scholarshipId!));
      progAsync.whenData((prog) {
        if (prog != null && !_loadedExisting) {
          _loadedExisting = true;
          _codeCtrl.text = prog.code;
          _nameCtrl.text = prog.name;
          _organizerCtrl.text = prog.organizer;
          _quotaCtrl.text = '${prog.quota}';
          _periodCtrl.text = prog.period;
          _coverageCtrl.text = prog.coverage ?? '';
          _descCtrl.text = prog.description ?? '';
          _category = prog.category;
          _status = prog.status;
          _programScope = prog.programScope;
          _externalUrlCtrl.text = prog.externalUrl ?? '';
          _startDate = prog.registrationStart;
          _deadlineDate = prog.registrationDeadline;
          if (prog.requirements.isNotEmpty) {
            _reqsCtrl.text = prog.requirements.map((r) => r.requirementText).join('\n');
          }
          for (final opt in _docOptions) {
            final match = prog.requiredDocuments.where((d) => d.docCode == opt.docCode).toList();
            opt.selected = match.isNotEmpty;
            if (match.isNotEmpty) opt.isRequired = match.first.isRequired;
          }
          for (final c in prog.criteria) {
            if (c.code == 'IPK') _weightIpkCtrl.text = c.weight.toStringAsFixed(0);
            if (c.code == 'PRESTASI' || c.code == 'TALENTA') _weightPrestasiCtrl.text = c.weight.toStringAsFixed(0);
            if (c.code == 'EKONOMI') _weightEkonomiCtrl.text = c.weight.toStringAsFixed(0);
            if (c.code == 'KEAKTIFAN' || c.code == 'DEDIKASI' || c.code == 'MOTIVASI') _weightKeaktifanCtrl.text = c.weight.toStringAsFixed(0);
          }
        }
      });
    }

    return ResponsiveLayout(
      currentRoute: '/admin-scholarships',
      user: user,
      title: _isEdit ? 'Edit Program Beasiswa' : 'Buat Program Beasiswa Baru',
      onLogout: () {
        ref.read(authProvider.notifier).signOut();
        context.go('/login');
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Informasi Utama Program', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: CustomTextField(label: 'Kode Program', controller: _codeCtrl, validator: AppValidators.requiredField, isRequired: true, hint: 'AKAD-2026')),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: CustomTextField(label: 'Nama Program Beasiswa', controller: _nameCtrl, validator: AppValidators.requiredField, isRequired: true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _category,
                              decoration: const InputDecoration(labelText: 'Kategori'),
                              items: const [
                                DropdownMenuItem(value: 'Akademik', child: Text('Akademik')),
                                DropdownMenuItem(value: 'Bantuan Finansial', child: Text('Bantuan Finansial')),
                                DropdownMenuItem(value: 'Talenta & Inovasi', child: Text('Talenta & Inovasi')),
                              ],
                              onChanged: (v) => setState(() => _category = v ?? 'Akademik'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _programScope,
                              decoration: const InputDecoration(labelText: 'Cakupan Program'),
                              items: const [
                                DropdownMenuItem(value: 'internal', child: Text('Internal Kampus')),
                                DropdownMenuItem(value: 'partner', child: Text('Mitra EduGrant')),
                                DropdownMenuItem(value: 'external', child: Text('Eksternal (Pelacakan)')),
                              ],
                              onChanged: (v) => setState(() => _programScope = v ?? 'internal'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _status,
                              decoration: const InputDecoration(labelText: 'Status Publikasi'),
                              items: const [
                                DropdownMenuItem(value: 'published', child: Text('Published (Buka)')),
                                DropdownMenuItem(value: 'draft', child: Text('Draft')),
                                DropdownMenuItem(value: 'closed', child: Text('Closed (Tutup)')),
                                DropdownMenuItem(value: 'archived', child: Text('Archived')),
                              ],
                              onChanged: (v) => setState(() => _status = v ?? 'published'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(child: CustomTextField(label: 'Penyelenggara', controller: _organizerCtrl, isRequired: true)),
                          const SizedBox(width: 12),
                          Expanded(child: CustomTextField(label: 'Kuota', controller: _quotaCtrl, keyboardType: TextInputType.number, isRequired: true)),
                          const SizedBox(width: 12),
                          Expanded(child: CustomTextField(label: 'Periode', controller: _periodCtrl, isRequired: true)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickDate(isStart: true),
                              icon: const Icon(Icons.date_range, size: 18),
                              label: Text('Mulai: ${_startDate.toIso8601String().split("T").first}'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickDate(isStart: false),
                              icon: const Icon(Icons.event_busy, size: 18),
                              label: Text('Deadline: ${_deadlineDate.toIso8601String().split("T").first}'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(label: 'Cakupan Bantuan / Dana', controller: _coverageCtrl),
                      const SizedBox(height: 14),
                      if (_programScope == 'external') ...[
                        CustomTextField(label: 'Tautan Pendaftaran Eksternal', controller: _externalUrlCtrl, hint: 'https://...'),
                        const SizedBox(height: 14),
                      ],
                      CustomTextField(label: 'Deskripsi Program', controller: _descCtrl, maxLines: 3),
                      const SizedBox(height: 14),
                      CustomTextField(label: 'Syarat Kualifikasi (1 baris = 1 poin)', controller: _reqsCtrl, maxLines: 4),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Checklist Dokumen Dinamis
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Checklist Dokumen Persyaratan Dinamis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      ..._docOptions.map((opt) => CheckboxListTile(
                            value: opt.selected,
                            title: Text(opt.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text(opt.description, style: const TextStyle(fontSize: 11)),
                            secondary: opt.selected
                                ? DropdownButton<bool>(
                                    value: opt.isRequired,
                                    items: const [
                                      DropdownMenuItem(value: true, child: Text('Wajib', style: TextStyle(fontSize: 12, color: AppColors.danger))),
                                      DropdownMenuItem(value: false, child: Text('Opsional', style: TextStyle(fontSize: 12))),
                                    ],
                                    onChanged: (v) => setState(() => opt.isRequired = v ?? true),
                                  )
                                : null,
                            onChanged: (v) => setState(() => opt.selected = v ?? false),
                          )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Bobot Kriteria (Total 100%)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Bobot Kriteria Penilaian (Total = 100%)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(
                            'Total: $_totalWeight%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _totalWeight == 100 ? AppColors.success : AppColors.danger,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: CustomTextField(label: 'IPK (%)', controller: _weightIpkCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
                          const SizedBox(width: 10),
                          Expanded(child: CustomTextField(label: 'Prestasi (%)', controller: _weightPrestasiCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
                          const SizedBox(width: 10),
                          Expanded(child: CustomTextField(label: 'Ekonomi (%)', controller: _weightEkonomiCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
                          const SizedBox(width: 10),
                          Expanded(child: CustomTextField(label: 'Keaktifan (%)', controller: _weightKeaktifanCtrl, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  CustomButton(
                    label: 'Batal',
                    variant: ButtonVariant.secondary,
                    onPressed: () => context.go('/admin-scholarships'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomButton(
                      label: _isEdit ? 'Simpan Perubahan Program' : 'Terbitkan Program Beasiswa',
                      isLoading: _isSaving,
                      onPressed: _saveProgram,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
