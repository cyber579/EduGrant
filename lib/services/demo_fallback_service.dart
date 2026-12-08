import '../models/scholarship.dart';

/// Data fallback offline (hanya digunakan jika Supabase belum dihubungkan / Mode Demo Lokal).
/// Selaras dengan DEFAULT_SCHOLARSHIPS pada js/data.js aplikasi web referensi.
class DemoFallbackService {
  DemoFallbackService._();

  static List<ScholarshipProgram> getDemoScholarships() {
    final now = DateTime.now();
    return [
      ScholarshipProgram(
        id: 'DEMO-SCH-001',
        code: 'AKAD-2026',
        name: 'Beasiswa Prestasi Akademik EduGrant 2026',
        category: 'Akademik',
        organizer: 'Yayasan EduGrant Nusantara',
        description:
            'Program apresiasi pendanaan pendidikan penuh selama 2 semester bagi mahasiswa berprestasi akademik unggul dengan IPK minimal 3.50.',
        objective: 'Mendorong daya saing akademik mahasiswa berprestasi tinggi.',
        quota: 25,
        period: 'Ganjil 2026/2027',
        registrationStart: now.subtract(const Duration(days: 20)),
        registrationDeadline: now.add(const Duration(days: 6)),
        coverage: 'Biaya UKT Penuh + Uang Saku Rp 1.500.000 / bulan',
        status: 'published',
        programScope: 'internal',
        requirements: [
          ScholarshipRequirement(
            id: 'req-1',
            scholarshipProgramId: 'DEMO-SCH-001',
            requirementText: 'Mahasiswa aktif program S1 / D4 semester 3 hingga 7',
            displayOrder: 1,
          ),
          ScholarshipRequirement(
            id: 'req-2',
            scholarshipProgramId: 'DEMO-SCH-001',
            requirementText: 'Indeks Prestasi Kumulatif (IPK) minimal 3.50 skala 4.00',
            displayOrder: 2,
          ),
          ScholarshipRequirement(
            id: 'req-3',
            scholarshipProgramId: 'DEMO-SCH-001',
            requirementText: 'Tidak sedang menerima beasiswa dari institusi lain',
            displayOrder: 3,
          ),
        ],
        requiredDocuments: [
          RequiredDocument(
            id: 'doc-ktm',
            scholarshipProgramId: 'DEMO-SCH-001',
            docCode: 'doc-ktm',
            documentName: 'Kartu Tanda Mahasiswa (KTM)',
            description: 'Scan KTM asli yang masih aktif',
            isRequired: true,
            displayOrder: 1,
          ),
          RequiredDocument(
            id: 'doc-ktp',
            scholarshipProgramId: 'DEMO-SCH-001',
            docCode: 'doc-ktp',
            documentName: 'Kartu Tanda Penduduk (KTP)',
            description: 'Scan KTP asli',
            isRequired: true,
            displayOrder: 2,
          ),
          RequiredDocument(
            id: 'doc-transkrip',
            scholarshipProgramId: 'DEMO-SCH-001',
            docCode: 'doc-transkrip',
            documentName: 'Transkrip Nilai Semester Terakhir',
            description: 'Transkrip nilai resmi bertanda tangan KAPRODI',
            isRequired: true,
            displayOrder: 3,
          ),
          RequiredDocument(
            id: 'doc-sertifikat',
            scholarshipProgramId: 'DEMO-SCH-001',
            docCode: 'doc-sertifikat',
            documentName: 'Sertifikat Prestasi Akademik',
            description: 'Piagam lomba ilmiah / olimpiade (Opsional)',
            isRequired: false,
            displayOrder: 4,
          ),
        ],
        criteria: [
          Criterion(id: 'c1', scholarshipProgramId: 'DEMO-SCH-001', code: 'IPK', name: 'Nilai IPK', weight: 35),
          Criterion(id: 'c2', scholarshipProgramId: 'DEMO-SCH-001', code: 'PRESTASI', name: 'Prestasi & Karya', weight: 30),
          Criterion(id: 'c3', scholarshipProgramId: 'DEMO-SCH-001', code: 'EKONOMI', name: 'Kondisi Ekonomi', weight: 20),
          Criterion(id: 'c4', scholarshipProgramId: 'DEMO-SCH-001', code: 'KEAKTIFAN', name: 'Keaktifan Organisasi', weight: 15),
        ],
      ),
      ScholarshipProgram(
        id: 'DEMO-SCH-002',
        code: 'BANTUAN-2026',
        name: 'Beasiswa Bantuan Pendidikan EduGrant (Finansial)',
        category: 'Bantuan Finansial',
        organizer: 'Direktorat Pengabdian EduGrant',
        description:
            'Bantuan biaya hidup dan keringanan UKT bagi mahasiswa berdedikasi tinggi dari keluarga berpenghasilan terbatas.',
        objective: 'Mencegah putus kuliah bagi mahasiswa potensial.',
        quota: 50,
        period: 'Ganjil 2026/2027',
        registrationStart: now.subtract(const Duration(days: 10)),
        registrationDeadline: now.add(const Duration(days: 2)),
        coverage: 'Bantuan UKT 75% + Subsidi Buku Rp 750.000 / semester',
        status: 'published',
        programScope: 'internal',
        requirements: [
          ScholarshipRequirement(
            id: 'req-4',
            scholarshipProgramId: 'DEMO-SCH-002',
            requirementText: 'Mahasiswa aktif D3 / D4 / S1 semester 1 sampai 8',
            displayOrder: 1,
          ),
          ScholarshipRequirement(
            id: 'req-5',
            scholarshipProgramId: 'DEMO-SCH-002',
            requirementText: 'IPK minimal 2.75',
            displayOrder: 2,
          ),
          ScholarshipRequirement(
            id: 'req-6',
            scholarshipProgramId: 'DEMO-SCH-002',
            requirementText: 'Penghasilan gabungan orang tua maksimal Rp 4.000.000 / bulan',
            displayOrder: 3,
          ),
        ],
        requiredDocuments: [
          RequiredDocument(
            id: 'doc-ktm-2',
            scholarshipProgramId: 'DEMO-SCH-002',
            docCode: 'doc-ktm',
            documentName: 'Kartu Tanda Mahasiswa (KTM)',
            isRequired: true,
            displayOrder: 1,
          ),
          RequiredDocument(
            id: 'doc-kk',
            scholarshipProgramId: 'DEMO-SCH-002',
            docCode: 'doc-kk',
            documentName: 'Kartu Keluarga (KK)',
            isRequired: true,
            displayOrder: 2,
          ),
          RequiredDocument(
            id: 'doc-penghasilan',
            scholarshipProgramId: 'DEMO-SCH-002',
            docCode: 'doc-penghasilan',
            documentName: 'Surat Keterangan Penghasilan / SKTM',
            isRequired: true,
            displayOrder: 3,
          ),
          RequiredDocument(
            id: 'doc-transkrip-2',
            scholarshipProgramId: 'DEMO-SCH-002',
            docCode: 'doc-transkrip',
            documentName: 'Transkrip Nilai Terakhir',
            isRequired: true,
            displayOrder: 4,
          ),
          RequiredDocument(
            id: 'doc-rekomendasi',
            scholarshipProgramId: 'DEMO-SCH-002',
            docCode: 'doc-rekomendasi',
            documentName: 'Surat Rekomendasi Dosen Wali',
            isRequired: false,
            displayOrder: 5,
          ),
        ],
        criteria: [
          Criterion(id: 'c5', scholarshipProgramId: 'DEMO-SCH-002', code: 'EKONOMI', name: 'Kebutuhan Ekonomi', weight: 45),
          Criterion(id: 'c6', scholarshipProgramId: 'DEMO-SCH-002', code: 'IPK', name: 'Capaian IPK', weight: 25),
          Criterion(id: 'c7', scholarshipProgramId: 'DEMO-SCH-002', code: 'MOTIVASI', name: 'Motivasi Belajar', weight: 15),
          Criterion(id: 'c8', scholarshipProgramId: 'DEMO-SCH-002', code: 'KEAKTIFAN', name: 'Keaktifan Sosial', weight: 15),
        ],
      ),
      ScholarshipProgram(
        id: 'DEMO-SCH-003',
        code: 'TALENTA-2026',
        name: 'Beasiswa Talenta Seni, Olahraga & Inovasi 2026',
        category: 'Talenta & Inovasi',
        organizer: 'EduGrant Creative & Sports Council',
        description:
            'Dukungan bagi mahasiswa berprestasi non-akademik tingkat regional, nasional, maupun internasional.',
        objective: 'Mewadahi talenta muda olahraga, seni, dan inovasi digital.',
        quota: 15,
        period: 'Ganjil 2026/2027',
        registrationStart: now.subtract(const Duration(days: 30)),
        registrationDeadline: now.subtract(const Duration(days: 2)),
        coverage: 'Pembebasan Biaya Kuliah + Dana Pembinaan Rp 2.500.000 / semester',
        status: 'published',
        programScope: 'partner',
        requirements: [
          ScholarshipRequirement(
            id: 'req-7',
            scholarshipProgramId: 'DEMO-SCH-003',
            requirementText: 'Mahasiswa aktif D3 / D4 / S1 semester 1 hingga 6',
            displayOrder: 1,
          ),
          ScholarshipRequirement(
            id: 'req-8',
            scholarshipProgramId: 'DEMO-SCH-003',
            requirementText: 'IPK minimal 3.00',
            displayOrder: 2,
          ),
        ],
        requiredDocuments: [
          RequiredDocument(
            id: 'doc-ktm-3',
            scholarshipProgramId: 'DEMO-SCH-003',
            docCode: 'doc-ktm',
            documentName: 'Kartu Tanda Mahasiswa (KTM)',
            isRequired: true,
            displayOrder: 1,
          ),
          RequiredDocument(
            id: 'doc-portofolio',
            scholarshipProgramId: 'DEMO-SCH-003',
            docCode: 'doc-portofolio',
            documentName: 'Portofolio Karya / Piagam Juara',
            isRequired: true,
            displayOrder: 2,
          ),
          RequiredDocument(
            id: 'doc-transkrip-3',
            scholarshipProgramId: 'DEMO-SCH-003',
            docCode: 'doc-transkrip',
            documentName: 'Transkrip Nilai Akademik',
            isRequired: true,
            displayOrder: 3,
          ),
        ],
        criteria: [
          Criterion(id: 'c9', scholarshipProgramId: 'DEMO-SCH-003', code: 'PRESTASI', name: 'Tingkat Kejuaraan', weight: 40),
          Criterion(id: 'c10', scholarshipProgramId: 'DEMO-SCH-003', code: 'PORTOFOLIO', name: 'Kualitas Portofolio', weight: 30),
          Criterion(id: 'c11', scholarshipProgramId: 'DEMO-SCH-003', code: 'IPK', name: 'Kestabilan IPK', weight: 20),
          Criterion(id: 'c12', scholarshipProgramId: 'DEMO-SCH-003', code: 'KEAKTIFAN', name: 'Kontribusi Kampus', weight: 10),
        ],
      ),
    ];
  }
}
