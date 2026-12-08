import 'scholarship.dart';

/// Model Penilaian Kriteria (Tabel: public.scores)
class Score {
  final String id;
  final String registrationId;
  final String criterionId;
  final double rawScore;
  final double weightedScore;
  final String evaluatorId;
  final String? notes;
  final Criterion? criterion;

  Score({
    required this.id,
    required this.registrationId,
    required this.criterionId,
    required this.rawScore,
    required this.weightedScore,
    required this.evaluatorId,
    this.notes,
    this.criterion,
  });

  factory Score.fromJson(Map<String, dynamic> json) {
    return Score(
      id: json['id'] as String,
      registrationId: json['registration_id'] as String,
      criterionId: json['criterion_id'] as String,
      rawScore: json['raw_score'] is num ? (json['raw_score'] as num).toDouble() : double.tryParse(json['raw_score'].toString()) ?? 0.0,
      weightedScore: json['weighted_score'] is num ? (json['weighted_score'] as num).toDouble() : double.tryParse(json['weighted_score'].toString()) ?? 0.0,
      evaluatorId: json['evaluator_id'] as String? ?? '',
      notes: json['notes'] as String?,
      criterion: json['criteria'] != null ? Criterion.fromJson(json['criteria'] as Map<String, dynamic>) : null,
    );
  }
}
