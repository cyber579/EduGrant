/// Model Persyaratan Kualifikasi Umum (Tabel: public.scholarship_requirements)
class ScholarshipRequirement {
  final String id;
  final String scholarshipProgramId;
  final String requirementText;
  final int displayOrder;

  ScholarshipRequirement({
    required this.id,
    required this.scholarshipProgramId,
    required this.requirementText,
    this.displayOrder = 1,
  });

  factory ScholarshipRequirement.fromJson(Map<String, dynamic> json) {
    return ScholarshipRequirement(
      id: json['id'] as String,
      scholarshipProgramId: json['scholarship_program_id'] as String? ?? '',
      requirementText: json['requirement_text'] as String? ?? '',
      displayOrder: json['display_order'] is int ? json['display_order'] : int.tryParse(json['display_order'].toString()) ?? 1,
    );
  }
}

/// Model Persyaratan Dokumen Dinamis (Tabel: public.required_documents)
class RequiredDocument {
  final String id;
  final String scholarshipProgramId;
  final String docCode;
  final String documentName;
  final String? description;
  final bool isRequired;
  final List<String> allowedMimeTypes;
  final int maxFileSizeKb;
  final int displayOrder;

  RequiredDocument({
    required this.id,
    required this.scholarshipProgramId,
    required this.docCode,
    required this.documentName,
    this.description,
    this.isRequired = true,
    this.allowedMimeTypes = const ['application/pdf', 'image/jpeg', 'image/png'],
    this.maxFileSizeKb = 5120,
    this.displayOrder = 1,
  });

  factory RequiredDocument.fromJson(Map<String, dynamic> json) {
    return RequiredDocument(
      id: json['id'] as String,
      scholarshipProgramId: json['scholarship_program_id'] as String? ?? '',
      docCode: json['doc_code'] as String? ?? '',
      documentName: json['document_name'] as String? ?? '',
      description: json['description'] as String?,
      isRequired: json['is_required'] as bool? ?? true,
      allowedMimeTypes: (json['allowed_mime_types'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['application/pdf', 'image/jpeg', 'image/png'],
      maxFileSizeKb: json['max_file_size_kb'] is int ? json['max_file_size_kb'] : int.tryParse(json['max_file_size_kb'].toString()) ?? 5120,
      displayOrder: json['display_order'] is int ? json['display_order'] : int.tryParse(json['display_order'].toString()) ?? 1,
    );
  }
}

/// Model Kriteria Penilaian Berbobot (Tabel: public.criteria)
class Criterion {
  final String id;
  final String scholarshipProgramId;
  final String code;
  final String name;
  final String? description;
  final double weight;
  final String scoringMethod;
  final int displayOrder;

  Criterion({
    required this.id,
    required this.scholarshipProgramId,
    required this.code,
    required this.name,
    this.description,
    required this.weight,
    this.scoringMethod = 'weighted_average',
    this.displayOrder = 1,
  });

  factory Criterion.fromJson(Map<String, dynamic> json) {
    return Criterion(
      id: json['id'] as String,
      scholarshipProgramId: json['scholarship_program_id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      weight: json['weight'] is num ? (json['weight'] as num).toDouble() : double.tryParse(json['weight'].toString()) ?? 0.0,
      scoringMethod: json['scoring_method'] as String? ?? 'weighted_average',
      displayOrder: json['display_order'] is int ? json['display_order'] : int.tryParse(json['display_order'].toString()) ?? 1,
    );
  }
}

/// Model Program Beasiswa (Tabel: public.scholarship_programs)
class ScholarshipProgram {
  final String id;
  final String code;
  final String name;
  final String category;
  final String organizer;
  final String? description;
  final String? objective;
  final int quota;
  final String period;
  final DateTime registrationStart;
  final DateTime registrationDeadline;
  final String? coverage;
  final String status; // 'draft', 'published', 'closed', 'archived'
  final String programScope; // 'internal', 'partner', 'external'
  final String? externalUrl;
  final DateTime? updatedAt;
  final List<ScholarshipRequirement> requirements;
  final List<RequiredDocument> requiredDocuments;
  final List<Criterion> criteria;

  ScholarshipProgram({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.organizer,
    this.description,
    this.objective,
    required this.quota,
    required this.period,
    required this.registrationStart,
    required this.registrationDeadline,
    this.coverage,
    this.status = 'published',
    this.programScope = 'internal',
    this.externalUrl,
    this.updatedAt,
    this.requirements = const [],
    this.requiredDocuments = const [],
    this.criteria = const [],
  });

  bool get isExpired {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deadlineDay = DateTime(
      registrationDeadline.year,
      registrationDeadline.month,
      registrationDeadline.day,
    );
    return today.isAfter(deadlineDay);
  }

  bool get isOpen => status == 'published' && !isExpired;

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deadlineDay = DateTime(
      registrationDeadline.year,
      registrationDeadline.month,
      registrationDeadline.day,
    );
    return deadlineDay.difference(today).inDays;
  }

  String get effectiveStatus => (status == 'published' && isExpired) ? 'closed' : status;

  factory ScholarshipProgram.fromJson(Map<String, dynamic> json) {
    return ScholarshipProgram(
      id: json['id'] as String,
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? 'Akademik',
      organizer: json['organizer'] as String? ?? 'EduGrant',
      description: json['description'] as String?,
      objective: json['objective'] as String?,
      quota: json['quota'] is int ? json['quota'] : int.tryParse(json['quota'].toString()) ?? 1,
      period: json['period'] as String? ?? '',
      registrationStart: json['registration_start'] != null
          ? DateTime.tryParse(json['registration_start'].toString()) ?? DateTime.now()
          : DateTime.now(),
      registrationDeadline: json['registration_deadline'] != null
          ? DateTime.tryParse(json['registration_deadline'].toString()) ?? DateTime.now()
          : DateTime.now(),
      coverage: json['coverage'] as String?,
      status: json['status'] as String? ?? 'published',
      programScope: json['program_scope'] as String? ?? 'internal',
      externalUrl: json['external_url'] as String?,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
      requirements: (json['scholarship_requirements'] as List<dynamic>?)
              ?.map((e) => ScholarshipRequirement.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      requiredDocuments: (json['required_documents'] as List<dynamic>?)
              ?.map((e) => RequiredDocument.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      criteria: (json['criteria'] as List<dynamic>?)
              ?.map((e) => Criterion.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
