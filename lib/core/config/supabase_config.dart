import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Konfigurasi Terpusat Supabase, AI API, & ML Service untuk EduGrant.
/// Menerapkan least-privilege: hanya menggunakan SUPABASE_URL & Publishable/Anon Key.
class SupabaseConfig {
  SupabaseConfig._();

  static const String defaultUrl = 'https://ojgrziewecqjdkxlceuo.supabase.co';
  static const String defaultPublishableKey =
      'sb_publishable_K03ExGgbM2krLCiZYfpdew_XDv1CkGS';
  static const String defaultMlUrl = 'http://127.0.0.1:8000';
  static const String storageBucket = 'scholarship-documents';
  static const String androidOAuthRedirect = 'id.ac.edugrant.app://login-callback';

  static String get emailRedirectUrl =>
      kIsWeb ? Uri.base.origin : androidOAuthRedirect;

  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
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
    defaultValue: '',
  );
  static const String _envAiUrl = String.fromEnvironment(
    'AI_API_URL',
    defaultValue: '',
  );

  static String _resolveUrl() {
    final env = _envUrl.trim();
    if (env.isNotEmpty && !isPlaceholder(env)) {
      return env;
    }
    return defaultUrl;
  }

  static String _resolvePublishableKey() {
    final pub = _envPublishableKey.trim();
    if (pub.isNotEmpty && !isPlaceholder(pub) && !isServiceRoleKey(pub)) {
      return pub;
    }
    final anon = _envAnonKey.trim();
    if (anon.isNotEmpty && !isPlaceholder(anon) && !isServiceRoleKey(anon)) {
      return anon;
    }
    return defaultPublishableKey;
  }

  static String _runtimeUrl = _resolveUrl();
  static String _runtimePublishableKey = _resolvePublishableKey();
  static String _runtimeMlUrl =
      _envMlUrl.trim().isNotEmpty ? _envMlUrl.trim() : defaultMlUrl;
  static String _runtimeAiUrl = _envAiUrl.trim();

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

  /// Muat konfigurasi runtime dengan prioritas:
  /// 1. Build-time --dart-define
  /// 2. Konfigurasi default terpusat
  /// Nilai SharedPreferences lama tidak pernah menimpa konfigurasi Supabase yang valid.
  static Future<void> loadSavedConfig() async {
    _runtimeUrl = _resolveUrl();
    _runtimePublishableKey = _resolvePublishableKey();
    _runtimeMlUrl =
        _envMlUrl.trim().isNotEmpty ? _envMlUrl.trim() : defaultMlUrl;
    _runtimeAiUrl = _envAiUrl.trim();

    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_prefUrlKey)) {
        await prefs.remove(_prefUrlKey);
      }
      if (prefs.containsKey(_prefKeyKey)) {
        await prefs.remove(_prefKeyKey);
      }

      if (_envMlUrl.trim().isEmpty) {
        final savedMl = prefs.getString(_prefMlUrlKey);
        if (savedMl != null && savedMl.trim().isNotEmpty) {
          _runtimeMlUrl = savedMl.trim();
        }
      }
      if (_envAiUrl.trim().isEmpty) {
        final savedAi = prefs.getString(_prefAiUrlKey);
        if (savedAi != null && savedAi.trim().isNotEmpty) {
          _runtimeAiUrl = savedAi.trim();
        }
      }
    } catch (_) {
      // Ignore storage error during tests
    }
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
