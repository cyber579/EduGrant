# 🎓 EduGrant Flutter — Multiplatform Scholarship Management (Android & Web)

Aplikasi mobile (Android) dan web terpadu untuk sistem pengelolaan dan seleksi beasiswa **EduGrant**, dikembangkan menggunakan **Flutter & Dart** dengan backend **Supabase (PostgreSQL, Supabase Auth, & Private Storage)**.

---

## 🚀 Fitur Utama Multi-Platform

1. **Autentikasi & Otorisasi:**
   - Registrasi mahasiswa baru terhubung ke Supabase Auth & tabel `students`.
   - Login dengan pemisahan peran (*role-based*) untuk Mahasiswa dan Administrator.
   - Fitur *Quick 1-Click Demo Login* untuk kemudahan demonstrasi.
2. **Katalog & Detail Beasiswa:**
   - Filter beasiswa per kategori (*Akademik*, *Bantuan Finansial*, *Talenta & Inovasi*).
   - Checklist kualifikasi umum dan persyaratan berkas dinamis (*wajib* vs *opsional*).
   - Matriks bobot kriteria penilaian seleksi (*Weighted Criteria*).
3. **Formulir Pendaftaran Stepper (6 Langkah):**
   - Langkah 1: Data Pribadi Mahasiswa.
   - Langkah 2: Data Riwayat Akademik (IPK, Semester, Fakultas).
   - Langkah 3: Kondisi Ekonomi Keluarga & Jumlah Tanggungan.
   - Langkah 4: Unggah Berkas Persyaratan Dinamis (PDF/JPG/PNG maks 5 MB).
   - Langkah 5: Review Kelengkapan & Pernyataan Keabsahan Data.
   - Langkah 6: Submit Final, penerbitan Nomor Registrasi unik (`EDUG/YYYY/XXXX`), dan proteksi pendaftaran ganda (*anti-duplicate check*).
4. **Hub Dokumen & Feedback Revisi:**
   - Pemantauan status per berkas (*Menunggu Verifikasi*, *Terverifikasi*, *Perlu Perbaikan*).
   - Kotak catatan perbaikan resmi dari panitia verifikator.
   - Aksi unggah ulang (*re-upload*) berkas perbaikan.
   - Pratinjau berkas privat via *Temporary Signed URL* (180 detik).
5. **Meja Verifikasi Berkas Administrator:**
   - Filter berkas berdasarkan status verifikasi.
   - Aksi **[✓ Terima]** dan **[⚠️ Minta Perbaikan]** dengan catatan wajib.
   - Sinkronisasi instan ke database dan pemicu otomasi evaluasi kelayakan administrasi.
6. **Penilaian Berbobot & Pemeringkatan (Scoring & Ranking):**
   - Proteksi aturan integritas: hanya kandidat dengan seluruh berkas wajib terverifikasi yang dapat dinilai.
   - Form penilaian per kriteria berbobot (0–100).
   - Pemeringkatan otomatis (*Rank 1, 2, 3...*).
7. **Penetapan Hasil Kelulusan & SK Resmi:**
   - Penetapan kelulusan (*Lolos / Tidak Lolos*), input nomor SK resmi, dan jadwal pencairan dana.
   - Pengumuman hasil resmi di portal mahasiswa & simulasi cetak sertifikat kelulusan digital.

---

## 📂 Struktur Proyek

```text
edugrant_flutter/
├── android/                   # Konfigurasi platform Android
├── web/                       # Konfigurasi platform Web
├── assets/                    # Gambar dan ikon aplikasi
├── lib/
│   ├── main.dart              # Entrypoint aplikasi Flutter & inisialisasi Supabase
│   ├── core/
│   │   ├── config/            # SupabaseConfig & validasi keamanan
│   │   ├── constants/         # AppColors, AppConstants
│   │   ├── theme/             # Material 3 light theme matching EduGrant design
│   │   ├── routing/           # GoRouter deklaratif (semua route aplikasi)
│   │   └── utils/             # Formatters mata uang Rupiah, tanggal, & validator
│   ├── models/                # UserProfile, Student, Scholarship, Document, Registration, Score, SelectionResult
│   ├── services/
│   │   └── supabase_service.dart # Centralized Auth, PostgreSQL CRUD, & Storage
│   ├── features/
│   │   ├── auth/              # AuthController, LoginScreen, RegisterScreen
│   │   ├── dashboard/         # StudentDashboardScreen, AdminDashboardScreen
│   │   ├── scholarships/      # ScholarshipListScreen, ScholarshipDetailScreen
│   │   ├── registration/      # StepperRegistrationScreen (6 steps) & ApplicationStatusScreen
│   │   ├── documents/         # DocumentHubScreen & DocumentPreviewDialog
│   │   ├── verification/      # AdminDocumentVerificationScreen
│   │   ├── selection/         # AdminScoringScreen
│   │   └── results/           # StudentResultScreen & AdminResultsScreen
│   └── shared/
│       └── widgets/           # ResponsiveLayout, CustomButton, CustomTextField, StatusBadge, AppToast
├── test/
└── pubspec.yaml
```

---

## 🛠️ Cara Menjalankan Aplikasi

### 1. Prasyarat Lingkungan
Pastikan Flutter SDK (versi >= 3.19.0) telah terpasang di komputer Anda dan terdaftar pada *Environment Variables PATH*.

Periksa kesiapan Flutter dengan menjalankan:
```bash
flutter doctor
```

### 2. Mengambil Dependensi
Masuk ke folder `edugrant_flutter`:
```bash
cd edugrant_flutter
flutter pub get
```

### 3. Menjalankan di Google Chrome (Web)
```bash
flutter run -d chrome
```

Atau dengan menyematkan kredensial Supabase secara langsung:
```bash
flutter run -d chrome --dart-define=SUPABASE_URL=https://ojgrziewecqjdkxlceuo.supabase.co --dart-define=SUPABASE_ANON_KEY=your_publishable_key
```

### 4. Menjalankan di Android Emulator / Perangkat Fisik
Pastikan Android Emulator atau perangkat Android fisik dalam mode USB Debugging aktif:
```bash
flutter devices
flutter run -d android
```

### 5. Membangun Paket Distribusi
- **Membangun Web:**
  ```bash
  flutter build web --release
  ```
- **Membangun APK Android:**
  ```bash
  flutter build apk --release
  ```
- **Membangun Android App Bundle (AAB):**
  ```bash
  flutter build appbundle --release
  ```
