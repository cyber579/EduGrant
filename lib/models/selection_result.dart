/// Model Hasil Kelulusan Seleksi & SK (Tabel: public.results)
class SelectionResult {
  final String id;
  final String registrationId;
  final double finalScore;
  final int rank;
  final String decision; // 'lolos', 'tidak_lolos', 'menunggu'
  final DateTime announcementDate;
  final String? letterNumber; // Nomor SK
  final String? congratulationNote;
  final String? disbursementSchedule;
  final String? decidedBy;
  final DateTime? publishedAt;

  SelectionResult({
    required this.id,
    required this.registrationId,
    required this.finalScore,
    required this.rank,
    this.decision = 'menunggu',
    required this.announcementDate,
    this.letterNumber,
    this.congratulationNote,
    this.disbursementSchedule,
    this.decidedBy,
    this.publishedAt,
  });

  bool get isAccepted => decision == 'lolos';
  bool get isRejected => decision == 'tidak_lolos';
  bool get isPending => decision == 'menunggu';
  bool get isPublished => publishedAt != null && DateTime.now().isAfter(publishedAt!);

  factory SelectionResult.fromJson(Map<String, dynamic> json) {
    return SelectionResult(
      id: json['id'] as String,
      registrationId: json['registration_id'] as String,
      finalScore: json['final_score'] is num ? (json['final_score'] as num).toDouble() : double.tryParse(json['final_score'].toString()) ?? 0.0,
      rank: json['rank'] is int ? json['rank'] : int.tryParse(json['rank'].toString()) ?? 1,
      decision: json['decision'] as String? ?? 'menunggu',
      announcementDate: json['announcement_date'] != null
          ? DateTime.tryParse(json['announcement_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      letterNumber: json['letter_number'] as String?,
      congratulationNote: json['congratulation_note'] as String?,
      disbursementSchedule: json['disbursement_schedule'] as String?,
      decidedBy: json['decided_by'] as String?,
      publishedAt: json['published_at'] != null ? DateTime.tryParse(json['published_at'].toString()) : null,
    );
  }
}
