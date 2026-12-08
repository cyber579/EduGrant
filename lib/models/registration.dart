import 'student.dart';
import 'scholarship.dart';
import 'document.dart';
import 'selection_result.dart';

/// Model Pendaftaran Mahasiswa (Tabel: public.registrations)
class Registration {
  final String id;
  final String studentId;
  final String scholarshipProgramId;
  final String registrationNumber;
  final DateTime submittedAt;
  final String status;
  // 'draft', 'submitted', 'administration_pending', 'administration_verified', 'in_selection', 'accepted', 'rejected', 'completed'
  final String administrationStatus;
  final String? adminNotes;
  final Student? student;
  final ScholarshipProgram? scholarshipProgram;
  final List<UploadedDocument> uploadedDocuments;
  final SelectionResult? result;

  Registration({
    required this.id,
    required this.studentId,
    required this.scholarshipProgramId,
    required this.registrationNumber,
    required this.submittedAt,
    this.status = 'submitted',
    this.administrationStatus = 'Menunggu Verifikasi Administrasi',
    this.adminNotes,
    this.student,
    this.scholarshipProgram,
    this.uploadedDocuments = const [],
    this.result,
  });

  bool get isAdministrationVerified => status == 'administration_verified';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
  bool get isInSelection => status == 'in_selection';

  factory Registration.fromJson(Map<String, dynamic> json) {
    return Registration(
      id: json['id'] as String,
      studentId: json['student_id'] as String,
      scholarshipProgramId: json['scholarship_program_id'] as String,
      registrationNumber: json['registration_number'] as String? ?? '',
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      status: json['status'] as String? ?? 'submitted',
      administrationStatus: json['administration_status'] as String? ?? 'Menunggu Verifikasi Administrasi',
      adminNotes: json['admin_notes'] as String?,
      student: json['students'] != null ? Student.fromJson(json['students'] as Map<String, dynamic>) : null,
      scholarshipProgram: json['scholarship_programs'] != null
          ? ScholarshipProgram.fromJson(json['scholarship_programs'] as Map<String, dynamic>)
          : null,
      uploadedDocuments: (json['uploaded_documents'] as List<dynamic>?)
              ?.map((e) => UploadedDocument.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      result: json['results'] != null
          ? (json['results'] is List
              ? (json['results'].isNotEmpty ? SelectionResult.fromJson(json['results'].first as Map<String, dynamic>) : null)
              : SelectionResult.fromJson(json['results'] as Map<String, dynamic>))
          : null,
    );
  }
}
