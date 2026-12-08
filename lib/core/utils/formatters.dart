import 'package:intl/intl.dart';

/// Formatter utilitas untuk tanggal, mata uang Rupiah, dan ukuran berkas
class AppFormatters {
  AppFormatters._();

  static final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static String currency(dynamic amount) {
    if (amount == null) return 'Rp 0';
    final val = num.tryParse(amount.toString()) ?? 0;
    try {
      return _currencyFormat.format(val);
    } catch (_) {
      return 'Rp ${val.toStringAsFixed(0)}';
    }
  }

  static String date(dynamic dateValue) {
    if (dateValue == null) return '-';
    try {
      final dt = dateValue is DateTime
          ? dateValue
          : DateTime.parse(dateValue.toString());
      try {
        return DateFormat('d MMMM yyyy', 'id_ID').format(dt);
      } catch (_) {
        return DateFormat('yyyy-MM-dd').format(dt);
      }
    } catch (_) {
      return dateValue.toString();
    }
  }

  static String dateTime(dynamic dateValue) {
    if (dateValue == null) return '-';
    try {
      final dt = dateValue is DateTime
          ? dateValue
          : DateTime.parse(dateValue.toString());
      try {
        return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(dt);
      } catch (_) {
        return DateFormat('yyyy-MM-dd HH:mm').format(dt);
      }
    } catch (_) {
      return dateValue.toString();
    }
  }

  static String fileSize(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
