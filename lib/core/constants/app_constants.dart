/// Nilai konstanta aplikasi EduGrant
class AppConstants {
  AppConstants._();

  static const String appName = 'EduGrant';
  static const String appTagline = 'Sistem Pengelolaan & Seleksi Beasiswa Terpadu';

  // Batasan berkas upload sesuai spesifikasi database
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> allowedFileExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  // Durasi signed URL untuk preview berkas privat
  static const int signedUrlExpiresInSeconds = 180; // 3 menit
}
