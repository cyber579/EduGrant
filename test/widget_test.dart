import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:edugrant_flutter/core/config/supabase_config.dart';
import 'package:edugrant_flutter/core/utils/formatters.dart';
import 'package:edugrant_flutter/core/utils/validators.dart';
import 'package:edugrant_flutter/models/document.dart';
import 'package:edugrant_flutter/models/scholarship.dart';
import 'package:edugrant_flutter/models/student.dart';
import 'package:edugrant_flutter/features/documents/document_completeness_checker.dart';
import 'package:edugrant_flutter/features/notifications/deadline_notification_service.dart';
import 'package:edugrant_flutter/features/recommendations/recommendation_engine.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('EduGrant Core Security & Validators', () {
    test('SupabaseConfig blocks service_role and secret keys', () {
      expect(SupabaseConfig.isServiceRoleKey('sb_secret_123456789'), isTrue);
      expect(SupabaseConfig.isServiceRoleKey('service_role_key_admin'), isTrue);
      expect(SupabaseConfig.isServiceRoleKey('sb_publishable_safe_key_12345'), isFalse);
    });

    test('SupabaseConfig loads central defaults and ignores stale SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        'edugrant_supabase_url': 'https://stale-project.supabase.co',
        'edugrant_supabase_publishable_key': '',
      });

      await SupabaseConfig.loadSavedConfig();

      expect(SupabaseConfig.url, equals('https://ojgrziewecqjdkxlceuo.supabase.co'));
      expect(
        SupabaseConfig.publishableKey,
        equals('sb_publishable_K03ExGgbM2krLCiZYfpdew_XDv1CkGS'),
      );
      expect(SupabaseConfig.isConfigured, isTrue);
    });

    test('AppFormatters formats currency, date, and file size', () {
      expect(AppFormatters.currency(1500000), contains('1.500.000'));
      expect(AppFormatters.fileSize(2 * 1024 * 1024), equals('2.00 MB'));
      expect(AppFormatters.date('2026-12-10'), contains('2026'));
    });

    test('AppValidators validates email and GPA bounds', () {
      expect(AppValidators.email('test@student.ac.id'), isNull);
      expect(AppValidators.email('invalid-email'), isNotNull);
      expect(AppValidators.gpa('3.75'), isNull);
      expect(AppValidators.gpa('4.50'), isNotNull);
    });
  });

  group('EduGrant Peer-Review Refinements', () {
    final now = DateTime.now();

    final openAcademicProgram = ScholarshipProgram(
      id: 'p1',
      code: 'AKAD-2026',
      name: 'Beasiswa Prestasi Akademik',
      category: 'Akademik',
      organizer: 'EduGrant',
      quota: 25,
      period: '2026/2027',
      registrationStart: now.subtract(const Duration(days: 10)),
      registrationDeadline: now.add(const Duration(days: 3)),
      status: 'published',
      requirements: [
        ScholarshipRequirement(
          id: 'r1',
          scholarshipProgramId: 'p1',
          requirementText: 'IPK minimal 3.50 skala 4.00',
        ),
        ScholarshipRequirement(
          id: 'r2',
          scholarshipProgramId: 'p1',
          requirementText: 'Mahasiswa aktif semester 3 hingga 7',
        ),
      ],
      requiredDocuments: [
        RequiredDocument(
          id: 'd1',
          scholarshipProgramId: 'p1',
          docCode: 'doc-ktm',
          documentName: 'KTM',
          isRequired: true,
          displayOrder: 1,
        ),
        RequiredDocument(
          id: 'd2',
          scholarshipProgramId: 'p1',
          docCode: 'doc-transkrip',
          documentName: 'Transkrip Nilai',
          isRequired: true,
          displayOrder: 2,
        ),
        RequiredDocument(
          id: 'd3',
          scholarshipProgramId: 'p1',
          docCode: 'doc-sertifikat',
          documentName: 'Sertifikat Prestasi',
          isRequired: false,
          displayOrder: 3,
        ),
      ],
    );

    final expiredProgram = ScholarshipProgram(
      id: 'p2',
      code: 'OLD-2026',
      name: 'Beasiswa Tutup',
      category: 'Akademik',
      organizer: 'EduGrant',
      quota: 10,
      period: '2026/2027',
      registrationStart: now.subtract(const Duration(days: 40)),
      registrationDeadline: now.subtract(const Duration(days: 2)),
      status: 'published',
    );

    test('RecommendationEngine flags ineligible GPA and expired programs honestly', () {
      final lowGpaStudent = Student(
        id: 's1',
        profileId: 'u1',
        nim: '220101099',
        faculty: 'TI',
        studyProgram: 'Informatika',
        semester: 5,
        gpa: 3.10,
      );

      final recs = RecommendationEngine.evaluate(
        student: lowGpaStudent,
        programs: [openAcademicProgram, expiredProgram],
      );

      expect(recs.length, equals(2));
      expect(recs[0].isEligible, isFalse);
      expect(recs[0].unmetReasons.join(' '), contains('di bawah syarat minimum'));
      expect(recs[1].isEligible, isFalse);
      expect(recs[1].unmetReasons.join(' '), contains('tutup atau melewati batas waktu'));
    });

    test('DocumentCompletenessChecker distinguishes missing required vs optional documents', () {
      final uploaded = [
        UploadedDocument(
          id: 'u1',
          registrationId: 'reg1',
          requiredDocumentId: 'd1',
          storagePath: 'uid/reg1/d1/ktm.pdf',
          originalFilename: 'ktm.pdf',
          mimeType: 'application/pdf',
          fileSizeBytes: 102400,
          status: 'verified',
          uploadedAt: now,
        ),
      ];

      final report = DocumentCompletenessChecker.evaluate(
        requiredDocuments: openAcademicProgram.requiredDocuments,
        uploadedDocuments: uploaded,
      );

      expect(report.totalRequired, equals(2));
      expect(report.uploadedRequired, equals(1));
      expect(report.verifiedRequired, equals(1));
      expect(report.missingRequiredCount, equals(1));
      expect(report.totalOptional, equals(1));
      expect(report.uploadedOptional, equals(0));
      expect(report.isAllRequiredUploaded, isFalse);
      expect(report.isAllRequiredVerified, isFalse);
    });

    test('DeadlineNotificationService computes window keys and expired state', () {
      expect(DeadlineNotificationService.windowKeyFor(openAcademicProgram), equals('3d'));
      expect(DeadlineNotificationService.windowKeyFor(expiredProgram), equals('expired'));
    });
  });
}
