import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Konfigurasi Terpusat Supabase, AI API, & ML Service untuk EduGrant.
/// Menerapkan least-privilege: hanya menggunakan SUPABASE_URL & Publishable/Anon Key.
class SupabaseConfig {
  SupabaseConfig._();

  static const String defaultUrl = 'https://ojgrziewecqjdkxlceuo.supabase.co';
  static const String defaultMlUrl = 'http://127.0.0.1:8000';
  static const String storageBucket = 'scholarship-documents';
  static const String androidOAuthRedirect = 'id.ac.edugrant.app://login-callback';

  static String get emailRedirectUrl =>
      kIsWeb ? Uri.base.origin : androidOAuthRedirect;

  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: defaultUrl,
  );
  static const String _envPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );
  static const String _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const String _envMlUrl = String.fromEnvironment(
    'ML_API_URL',
    defaultValue: defaultMlUrl,
  );
  static const String _envAiUrl = String.fromEnvironment(
    'AI_API_URL',
    defaultValue: '',
  );

  static String _runtimeUrl = _envUrl;
  static String _runtimePublishableKey =
      _envPublishableKey.isNotEmpty ? _envPublishableKey : _envAnonKey;
  static String _runtimeMlUrl = _envMlUrl;
  static String _runtimeAiUrl = _envAiUrl;

  static const String _prefUrlKey = 'edugrant_supabase_url';
  static const String _prefKeyKey = 'edugrant_supabase_publishable_key';
  static const String _prefMlUrlKey = 'edugrant_ml_api_url';
  static const String _prefAiUrlKey = 'edugrant_ai_api_url';

  static String get url => _runtimeUrl.trim();
  static String get publishableKey => _runtimePublishableKey.trim();
  static String get anonKey => publishableKey;
  static String get mlApiUrl => _runtimeMlUrl.trim();
  static String get aiApiUrl => _runtimeAiUrl.trim().isNotEmpty
      ? _runtimeAiUrl.trim()
      : (url.isNotEmpty ? '$url/functions/v1/analyze-document' : '');

  static Future<void> loadSavedConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString(_prefUrlKey);
      final savedKey = prefs.getString(_prefKeyKey);
      final savedMl = prefs.getString(_prefMlUrlKey);
      final savedAi = prefs.getString(_prefAiUrlKey);

      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        _runtimeUrl = savedUrl.trim();
      }
      if (savedKey != null &&
          savedKey.trim().isNotEmpty &&
          !isServiceRoleKey(savedKey)) {
        _runtimePublishableKey = savedKey.trim();
      }
      if (savedMl != null && savedMl.trim().isNotEmpty) {
        _runtimeMlUrl = savedMl.trim();
      }
      if (savedAi != null && savedAi.trim().isNotEmpty) {
        _runtimeAiUrl = savedAi.trim();
      }
    } catch (_) {
      // Ignore storage error during tests
    }
  }

  static Future<void> saveConfig({
    required String url,
    required String publishableKey,
    String? mlApiUrl,
    String? aiApiUrl,
  }) async {
    final cleanUrl = url.trim();
    final cleanKey = publishableKey.trim();

    if (isServiceRoleKey(cleanKey)) {
      throw Exception(
        'Dilarang keras memasukkan service_role atau secret key ke aplikasi frontend!',
      );
    }

    _runtimeUrl = cleanUrl.isNotEmpty ? cleanUrl : defaultUrl;
    _runtimePublishableKey = cleanKey;
    if (mlApiUrl != null && mlApiUrl.trim().isNotEmpty) {
      _runtimeMlUrl = mlApiUrl.trim();
    }
    if (aiApiUrl != null) {
      _runtimeAiUrl = aiApiUrl.trim();
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, _runtimeUrl);
    await prefs.setString(_prefKeyKey, _runtimePublishableKey);
    await prefs.setString(_prefMlUrlKey, _runtimeMlUrl);
    await prefs.setString(_prefAiUrlKey, _runtimeAiUrl);
  }

  static Future<void> clearSavedConfig() async {
    _runtimeUrl = _envUrl;
    _runtimePublishableKey =
        _envPublishableKey.isNotEmpty ? _envPublishableKey : _envAnonKey;
    _runtimeMlUrl = _envMlUrl;
    _runtimeAiUrl = _envAiUrl;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUrlKey);
    await prefs.remove(_prefKeyKey);
    await prefs.remove(_prefMlUrlKey);
    await prefs.remove(_prefAiUrlKey);
  }

  /// Memeriksa apakah sebuah string adalah service_role atau secret key yang terlarang
  static bool isServiceRoleKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('service_role') || lower.startsWith('sb_secret_');
  }

  static bool isPlaceholder(String val) {
    final trimmed = val.trim();
    return trimmed.isEmpty ||
        trimmed.contains('your-project') ||
        trimmed.contains('your-anon-key') ||
        trimmed.contains('sb_publishable_...') ||
        trimmed.length < 20;
  }

  /// Memeriksa apakah kredensial sudah dikonfigurasi dan valid untuk client
  static bool get isConfigured =>
      !isPlaceholder(url) &&
      !isPlaceholder(publishableKey) &&
      !isServiceRoleKey(publishableKey);
}
