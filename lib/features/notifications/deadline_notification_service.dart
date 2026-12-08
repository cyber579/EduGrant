import 'package:shared_preferences/shared_preferences.dart';
import '../../models/scholarship.dart';
import '../../models/deadline_notification.dart';
import '../../services/supabase_service.dart';

/// Layanan Notifikasi Tenggat Waktu Beasiswa dengan Deduplikasi Anti-Spam.
/// Menghindari pengiriman berulang dan menangani program yang sudah ditutup/kedaluwarsa.
class DeadlineNotificationService {
  static final DeadlineNotificationService instance = DeadlineNotificationService._internal();
  DeadlineNotificationService._internal();

  static const String _readPrefPrefix = 'edugrant_notif_read_';

  /// Menentukan jendela pengingat berdasarkan sisa hari
  static String? windowKeyFor(ScholarshipProgram prog) {
    if (prog.status == 'draft' || prog.status == 'archived') return null;
    if (prog.status == 'closed' || prog.isExpired) return 'expired';

    final days = prog.daysRemaining;
    if (days == 0) return '0d';
    if (days <= 1) return '1d';
    if (days <= 3) return '3d';
    if (days <= 7) return '7d';
    return null;
  }

  Future<List<DeadlineNotification>> buildNotifications({
    required String userId,
    required List<ScholarshipProgram> programs,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final readKeys = prefs.getStringList('$_readPrefPrefix$userId')?.toSet() ?? <String>{};

    final List<DeadlineNotification> list = [];

    for (final prog in programs) {
      final wKey = windowKeyFor(prog);
      if (wKey == null) continue;

      final uniqueKey = '${prog.id}::$wKey';
      String title;
      String message;
      final isExpired = wKey == 'expired';

      if (isExpired) {
        title = 'Program Ditutup / Kedaluwarsa: ${prog.code}';
        message =
            'Pendaftaran "${prog.name}" telah berakhir. Program tidak lagi menerima pengajuan baru.';
      } else if (wKey == '0d') {
        title = 'Tenggat Hari Ini! ${prog.code}';
        message =
            'Hari ini adalah batas akhir pendaftaran "${prog.name}". Segera selesaikan unggah dokumen wajib Anda.';
      } else {
        title = 'Pengingat H-${prog.daysRemaining}: ${prog.code}';
        message =
            'Pendaftaran "${prog.name}" akan berakhir dalam ${prog.daysRemaining} hari. Pastikan seluruh dokumen wajib telah siap.';
      }

      list.add(
        DeadlineNotification(
          key: uniqueKey,
          scholarshipId: prog.id,
          scholarshipName: prog.name,
          reminderWindow: wKey,
          title: title,
          message: message,
          deadline: prog.registrationDeadline,
          isExpired: isExpired,
          isRead: readKeys.contains(uniqueKey),
          createdAt: DateTime.now(),
        ),
      );
    }

    // Sinkronkan log deduplikasi ke tabel deadline_notifications jika tersedia (non-blocking)
    if (SupabaseService.instance.isInitialized && list.isNotEmpty) {
      for (final notif in list) {
        try {
          await SupabaseService.instance.client.from('deadline_notifications').upsert({
            'profile_id': userId,
            'scholarship_program_id': notif.scholarshipId,
            'reminder_window': notif.reminderWindow,
            'title': notif.title,
            'message': notif.message,
          }, onConflict: 'profile_id, scholarship_program_id, reminder_window');
        } catch (_) {
          // Aman diabaikan bila tabel migrasi 006 belum dijalankan atau dalam mode demo
        }
      }
    }

    // Urutkan: belum dibaca + mendekati deadline lebih dulu, kedaluwarsa di bawah
    list.sort((a, b) {
      if (a.isExpired != b.isExpired) return a.isExpired ? 1 : -1;
      return a.deadline.compareTo(b.deadline);
    });

    return list;
  }

  Future<void> markAsRead(String userId, String notificationKey) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_readPrefPrefix$userId';
    final existing = prefs.getStringList(key) ?? <String>[];
    if (!existing.contains(notificationKey)) {
      existing.add(notificationKey);
      await prefs.setStringList(key, existing);
    }

    if (SupabaseService.instance.isInitialized) {
      final parts = notificationKey.split('::');
      if (parts.length == 2) {
        try {
          await SupabaseService.instance.client
              .from('deadline_notifications')
              .update({'is_read': true})
              .eq('profile_id', userId)
              .eq('scholarship_program_id', parts[0])
              .eq('reminder_window', parts[1]);
        } catch (_) {}
      }
    }
  }

  Future<void> markAllAsRead(String userId, List<DeadlineNotification> items) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_readPrefPrefix$userId';
    final existing = prefs.getStringList(key)?.toSet() ?? <String>{};
    for (final item in items) {
      existing.add(item.key);
    }
    await prefs.setStringList(key, existing.toList());
  }
}
