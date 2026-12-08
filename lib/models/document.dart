import 'scholarship.dart';

/// Model Riwayat Verifikasi Dokumen (Tabel: public.document_verifications)
class DocumentVerification {
  final String id;
  final String uploadedDocumentId;
  final String reviewerId;
  final String decision; // 'verified' atau 'revision_required'
  final String? notes;
  final DateTime reviewedAt;
  final String? reviewerName;

  DocumentVerification({
    required this.id,
    required this.uploadedDocumentId,
    required this.reviewerId,
    required this.decision,
    this.notes,
    required this.reviewedAt,
    this.reviewerName,
  });

  bool get isVerified => decision == 'verified';
  bool get isRevisionRequired => decision == 'revision_required';

  factory DocumentVerification.fromJson(Map<String, dynamic> json) {
    return DocumentVerification(
      id: json['id'] as String,
      uploadedDocumentId: json['uploaded_document_id'] as String,
      reviewerId: json['reviewer_id'] as String,
      decision: json['decision'] as String,
      notes: json['notes'] as String?,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      reviewerName: json['profiles'] != null ? (json['profiles'] as Map<String, dynamic>)['full_name'] as String? : null,
    );
  }
}

/// Model Berkas Fisik Terunggah (Tabel: public.uploaded_documents)
class UploadedDocument {
  final String id;
  final String registrationId;
  final String requiredDocumentId;
  final String storagePath;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final String status; // 'not_uploaded', 'pending', 'verified', 'revision_required'
  final String? adminNotes;
  final DateTime uploadedAt;
  final RequiredDocument? requiredDocument;
  final List<DocumentVerification> verifications;

  UploadedDocument({
    required this.id,
    required this.registrationId,
    required this.requiredDocumentId,
    required this.storagePath,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    this.status = 'pending',
    this.adminNotes,
    required this.uploadedAt,
    this.requiredDocument,
    this.verifications = const [],
  });

  bool get isPending => status == 'pending';
  bool get isVerified => status == 'verified';
  bool get isRevisionRequired => status == 'revision_required';

  factory UploadedDocument.fromJson(Map<String, dynamic> json) {
    return UploadedDocument(
      id: json['id'] as String,
      registrationId: json['registration_id'] as String,
      requiredDocumentId: json['required_document_id'] as String,
      storagePath: json['storage_path'] as String? ?? '',
      originalFilename: json['original_filename'] as String? ?? '',
      mimeType: json['mime_type'] as String? ?? 'application/pdf',
      fileSizeBytes: json['file_size_bytes'] is int ? json['file_size_bytes'] : int.tryParse(json['file_size_bytes'].toString()) ?? 0,
      status: json['status'] as String? ?? 'pending',
      adminNotes: json['admin_notes'] as String?,
      uploadedAt: json['uploaded_at'] != null
          ? DateTime.tryParse(json['uploaded_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      requiredDocument: json['required_documents'] != null
          ? RequiredDocument.fromJson(json['required_documents'] as Map<String, dynamic>)
          : null,
      verifications: (json['document_verifications'] as List<dynamic>?)
              ?.map((e) => DocumentVerification.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
