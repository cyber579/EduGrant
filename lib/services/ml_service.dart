import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/supabase_config.dart';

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
      algorithm: json['algorithm'] as String? ?? 'Random Forest Classifier',
      datasetNote: json['dataset_note'] as String? ?? '',
      keyFactors: (json['key_factors'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}

/// Service klien untuk memanggil layanan Machine Learning (FastAPI + scikit-learn).
/// Terpisah dari AI API sesuai ketentuan penugasan.
class MlService {
  static final MlService instance = MlService._internal();
  MlService._internal();

  Future<Map<String, dynamic>?> getModelInfo() async {
    final baseUrl = SupabaseConfig.mlApiUrl;
    if (baseUrl.isEmpty) return null;

    final response = await http
        .get(Uri.parse('$baseUrl/model-info'))
        .timeout(const Duration(seconds: 5));
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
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
    final baseUrl = SupabaseConfig.mlApiUrl;
    if (baseUrl.isEmpty) {
      throw Exception('URL ML Service belum diatur.');
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/predict'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'gpa': gpa,
            'semester': semester,
            'parent_income_million': parentIncomeMillion,
            'dependents_count': dependentsCount,
            'has_achievements': hasAchievements ? 1 : 0,
            'has_organization': hasOrganization ? 1 : 0,
            'doc_completeness_ratio': docCompletenessRatio,
            'program_category': programCategory,
            'min_gpa_required': minGpaRequired,
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      throw Exception('ML Service error HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return MlPredictionResult.fromJson(decoded);
  }
}
