/// Model Arsip Dokumen Reusable Mahasiswa (Tabel: public.student_document_vault)
class VaultDocument {
  final String id;
  final String studentId;
  final String docCode;
  final String documentName;
  final String storagePath;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final DateTime updatedAt;

  VaultDocument({
    required this.id,
    required this.studentId,
    required this.docCode,
    required this.documentName,
    required this.storagePath,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.updatedAt,
  });

  factory VaultDocument.fromJson(Map<String, dynamic> json) {
    return VaultDocument(
      id: json['id'] as String,
      studentId: json['student_id'] as String? ?? '',
      docCode: json['doc_code'] as String? ?? '',
      documentName: json['document_name'] as String? ?? '',
      storagePath: json['storage_path'] as String? ?? '',
      originalFilename: json['original_filename'] as String? ?? '',
      mimeType: json['mime_type'] as String? ?? 'application/pdf',
      fileSizeBytes: json['file_size_bytes'] is int
          ? json['file_size_bytes']
          : int.tryParse(json['file_size_bytes'].toString()) ?? 0,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
