/// Validator untuk input form pendaftaran & autentikasi
class AppValidators {
  AppValidators._();

  static String? requiredField(String? value, [String fieldName = 'Bidang ini']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Alamat email wajib diisi';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Format email tidak valid';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < 6) {
      return 'Kata sandi minimal 6 karakter';
    }
    return null;
  }

  static String? nim(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'NIM wajib diisi';
    }
    if (value.trim().length < 5) {
      return 'NIM tidak valid';
    }
    return null;
  }

  static String? gpa(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'IPK wajib diisi';
    }
    final val = double.tryParse(value.replaceAll(',', '.'));
    if (val == null || val < 0.0 || val > 4.0) {
      return 'IPK harus di antara 0.00 dan 4.00';
    }
    return null;
  }
}
