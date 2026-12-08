import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/supabase_config.dart';

class MlHealthStatus {
  final bool ok;
  final bool modelLoaded;
  final String selectedModel;
  final String message;

  const MlHealthStatus({
    required this.ok,
    required this.modelLoaded,
    this.selectedModel = '',
    required this.message,
  });
}

class MlPredictionResult {
  final bool isEligible;
  final double eligibilityProbability;
  final String recommendationTier;
  final String algorithm;
  final String datasetNote;
  final List<String> keyFactors;

  const MlPredictionResult({
    required this.isEligible,
    required this.eligibilityProbability,
    required this.recommendationTier,
    required this.algorithm,
    required this.datasetNote,
    required this.keyFactors,
  });

  factory MlPredictionResult.fromJson(Map<String, dynamic> json) {
    return MlPredictionResult(
      isEligible: json['is_eligible'] as bool? ?? false,
      eligibilityProbability: (json['eligibility_probability'] as num?)?.toDouble() ?? 0.0,
      recommendationTier: json['recommendation_tier'] as String? ?? 'Evaluasi',
      algorithm: json['algorithm'] as String? ?? 'Random Forest',
      datasetNote: json['dataset_note'] as String? ?? '',
      keyFactors: (json['key_factors'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

/// Service klien untuk memanggil layanan Machine Learning (FastAPI + scikit-learn).
/// Terpisah dari AI API dan tidak memblokir fitur aplikasi saat server ML offline.
class MlService {
  static final MlService instance = MlService._internal();

  final http.Client _client;
  final String? _baseUrlOverride;

  MlService._internal()
      : _client = http.Client(),
        _baseUrlOverride = null;

  MlService.withClient(http.Client client, {String? baseUrl})
      : _client = client,
        _baseUrlOverride = baseUrl;

  String get _baseUrl => (_baseUrlOverride ?? SupabaseConfig.mlApiUrl).trim().replaceAll(RegExp(r'/$'), '');

  Future<MlHealthStatus> checkHealth() async {
    final baseUrl = _baseUrl;
    if (baseUrl.isEmpty) {
      return const MlHealthStatus(
        ok: false,
        modelLoaded: false,
        message: 'URL layanan ML belum dikonfigurasi.',
      );
    }

    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final modelLoaded = decoded['model_loaded'] as bool? ?? false;
        final selectedModel = decoded['selected_model']?.toString() ?? 'Random Forest';
        final statusOk = decoded['status'] == 'ok' && modelLoaded;
        return MlHealthStatus(
          ok: statusOk,
          modelLoaded: modelLoaded,
          selectedModel: selectedModel,
          message: statusOk
              ? 'Layanan ML aktif ($selectedModel)'
              : 'Layanan ML aktif, namun model belum siap.',
        );
      }

      return MlHealthStatus(
        ok: false,
        modelLoaded: false,
        message: 'Layanan ML merespons HTTP ${response.statusCode}.',
      );
    } on TimeoutException {
      return const MlHealthStatus(
        ok: false,
        modelLoaded: false,
        message: 'Layanan ML timeout (tidak merespons).',
      );
    } catch (_) {
      return const MlHealthStatus(
        ok: false,
        modelLoaded: false,
        message: 'Layanan ML sedang tidak tersedia.',
      );
    }
  }

  Future<Map<String, dynamic>?> getModelInfo() async {
    final baseUrl = _baseUrl;
    if (baseUrl.isEmpty) return null;

    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/model-info'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<MlPredictionResult> predictEligibility({
    required double gpa,
    required int semester,
    required double parentIncomeMillion,
    required int dependentsCount,
    required bool hasAchievements,
    required bool hasOrganization,
    required double docCompletenessRatio,
    required String programCategory,
    required double minGpaRequired,
  }) async {
    final baseUrl = _baseUrl;
    if (baseUrl.isEmpty) {
      throw Exception('URL layanan ML belum dikonfigurasi.');
    }

    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/predict'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'gpa': gpa.clamp(0.0, 4.0),
              'semester': semester.clamp(1, 14),
              'parent_income_million': parentIncomeMillion.clamp(0.0, 100.0),
              'dependents_count': dependentsCount.clamp(1, 20),
              'has_achievements': hasAchievements ? 1 : 0,
              'has_organization': hasOrganization ? 1 : 0,
              'doc_completeness_ratio': docCompletenessRatio.clamp(0.0, 1.0),
              'program_category': programCategory.trim().isNotEmpty ? programCategory.trim() : 'Akademik',
              'min_gpa_required': minGpaRequired.clamp(0.0, 4.0),
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) {
        throw Exception('Layanan ML mengembalikan HTTP ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      return MlPredictionResult.fromJson(decoded);
    } on TimeoutException {
      throw Exception('Permintaan ke layanan ML melebihi batas waktu. Coba lagi nanti.');
    } on FormatException {
      throw Exception('Respons layanan ML tidak valid.');
    } catch (e) {
      if (e is Exception && e.toString().contains('Layanan ML')) rethrow;
      throw Exception('Layanan ML tidak dapat dijangkau saat ini. Evaluasi syarat aturan tetap berlaku.');
    }
  }
}
