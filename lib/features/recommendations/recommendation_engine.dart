import '../../models/scholarship.dart';
import '../../models/student.dart';
import '../../models/registration.dart';
import '../../models/vault_document.dart';
import '../../core/utils/formatters.dart';
import '../documents/document_completeness_checker.dart';

class DocumentReadinessInfo {
  final double ratio;
  final int fulfilledRequired;
  final int totalRequired;
  final String sourceLabel;

  const DocumentReadinessInfo({
    required this.ratio,
    required this.fulfilledRequired,
    required this.totalRequired,
    required this.sourceLabel,
  });
}

class ScholarshipRecommendation {
  final ScholarshipProgram program;
  final bool isEligible;
  final int matchScore; // 0 - 100
  final double? minGpaRequired;
  final List<String> matchedReasons;
  final List<String> unmetReasons;

  const ScholarshipRecommendation({
    required this.program,
    required this.isEligible,
    required this.matchScore,
    this.minGpaRequired,
    required this.matchedReasons,
    required this.unmetReasons,
  });
}

/// Mesin Rekomendasi Beasiswa yang Dapat Dijelaskan (Explainable Recommendation).
/// Tidak pernah menampilkan program yang tidak memenuhi syarat atau sudah tutup sebagai kecocokan terkonfirmasi.
class RecommendationEngine {
  RecommendationEngine._();

  /// Menghitung rasio kelengkapan dokumen wajib aktual (0.0 - 1.0) untuk program tertentu
  /// berdasarkan pendaftaran aktif mahasiswa (jika ada) atau Arsip Berkas (Vault).
  static DocumentReadinessInfo evaluateDocumentReadiness({
    required ScholarshipProgram program,
    Registration? activeRegistration,
    List<VaultDocument> vaultDocuments = const [],
  }) {
    final requiredDocs = program.requiredDocuments.where((d) => d.isRequired).toList();
    if (requiredDocs.isEmpty) {
      return const DocumentReadinessInfo(
        ratio: 1.0,
        fulfilledRequired: 0,
        totalRequired: 0,
        sourceLabel: 'Tanpa Berkas Wajib',
      );
    }

    if (activeRegistration != null && activeRegistration.scholarshipProgramId == program.id) {
      final report = DocumentCompletenessChecker.evaluate(
        requiredDocuments: program.requiredDocuments,
        uploadedDocuments: activeRegistration.uploadedDocuments,
      );
      return DocumentReadinessInfo(
        ratio: report.uploadCompletenessRatio,
        fulfilledRequired: report.uploadedRequired,
        totalRequired: report.totalRequired,
        sourceLabel: 'Pendaftaran Aktif',
      );
    }

    final vaultCodes = vaultDocuments
        .map((v) => v.docCode.trim().toLowerCase())
        .where((c) => c.isNotEmpty)
        .toSet();
    final matched = requiredDocs
        .where((req) => vaultCodes.contains(req.docCode.trim().toLowerCase()))
        .length;

    return DocumentReadinessInfo(
      ratio: matched / requiredDocs.length,
      fulfilledRequired: matched,
      totalRequired: requiredDocs.length,
      sourceLabel: matched > 0 ? 'Arsip Berkas' : 'Belum Ada Berkas',
    );
  }

  static double? extractMinGpa(ScholarshipProgram prog) {
    final textPool = [
      prog.description ?? '',
      ...prog.requirements.map((r) => r.requirementText),
    ].join(' ');
    final match = RegExp(r'ipk\s*(?:minimal|min\.?)?\s*(\d+[.,]\d+)', caseSensitive: false)
        .firstMatch(textPool);
    if (match != null) {
      return double.tryParse(match.group(1)!.replaceAll(',', '.'));
    }
    return null;
  }

  static double? extractMaxIncome(ScholarshipProgram prog) {
    final textPool = [
      prog.description ?? '',
      ...prog.requirements.map((r) => r.requirementText),
    ].join(' ');
    final match = RegExp(r'rp\.?\s*([\d.]+)', caseSensitive: false).firstMatch(textPool);
    if (match != null && textPool.toLowerCase().contains('penghasilan')) {
      final raw = match.group(1)!.replaceAll('.', '');
      return double.tryParse(raw);
    }
    return null;
  }

  static (int?, int?) extractSemesterRange(ScholarshipProgram prog) {
    final textPool = prog.requirements.map((r) => r.requirementText).join(' ');
    final match = RegExp(
      r'semester\s*(\d+)\s*(?:hingga|sampai|-|s/d)\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(textPool);
    if (match != null) {
      return (int.tryParse(match.group(1)!), int.tryParse(match.group(2)!));
    }
    return (null, null);
  }

  static List<ScholarshipRecommendation> evaluate({
    required Student student,
    required List<ScholarshipProgram> programs,
  }) {
    final List<ScholarshipRecommendation> results = [];

    for (final prog in programs) {
      final matched = <String>[];
      final unmet = <String>[];
      int score = 50;

      // 1. Status & Tenggat Program
      if (!prog.isOpen) {
        unmet.add('Program sudah tutup atau melewati batas waktu pendaftaran.');
        score -= 40;
      } else {
        matched.add('Pendaftaran masih dibuka (${prog.daysRemaining} hari tersisa).');
        score += 10;
      }

      // 2. Cek IPK Minimum
      final minGpa = extractMinGpa(prog);
      if (minGpa != null) {
        if (student.gpa >= minGpa) {
          matched.add(
            'IPK Anda (${student.gpa.toStringAsFixed(2)}) memenuhi syarat minimum (${minGpa.toStringAsFixed(2)}).',
          );
          score += 20;
          if (student.gpa >= minGpa + 0.25) score += 5;
        } else {
          unmet.add(
            'IPK Anda (${student.gpa.toStringAsFixed(2)}) berada di bawah syarat minimum (${minGpa.toStringAsFixed(2)}).',
          );
          score -= 35;
        }
      } else {
        matched.add('Tidak ada batasan IPK ketat yang dilanggar.');
        score += 10;
      }

      // 3. Cek Rentang Semester
      final (minSem, maxSem) = extractSemesterRange(prog);
      if (minSem != null && maxSem != null) {
        if (student.semester >= minSem && student.semester <= maxSem) {
          matched.add('Semester aktif (${student.semester}) sesuai rentang semester $minSem–$maxSem.');
          score += 10;
        } else {
          unmet.add('Semester Anda (${student.semester}) di luar rentang yang dipersyaratkan ($minSem–$maxSem).');
          score -= 25;
        }
      }

      // 4. Cek Penghasilan Orang Tua (khusus bantuan finansial)
      final maxIncome = extractMaxIncome(prog);
      if (maxIncome != null) {
        if (student.parentIncome <= maxIncome) {
          matched.add(
            'Penghasilan orang tua (${AppFormatters.currency(student.parentIncome)}) memenuhi batas maksimal (${AppFormatters.currency(maxIncome)}).',
          );
          score += 15;
        } else {
          unmet.add(
            'Penghasilan orang tua (${AppFormatters.currency(student.parentIncome)}) melebihi batas maksimal (${AppFormatters.currency(maxIncome)}).',
          );
          score -= 30;
        }
      }

      // 5. Profil Prestasi / Organisasi
      if ((student.achievements ?? '').trim().isNotEmpty &&
          prog.category.toLowerCase().contains('talenta')) {
        matched.add('Anda memiliki catatan prestasi yang relevan untuk kategori Talenta & Inovasi.');
        score += 10;
      }

      final isEligible = unmet.isEmpty;
      final clampedScore = score.clamp(0, 100);

      results.add(
        ScholarshipRecommendation(
          program: prog,
          isEligible: isEligible,
          matchScore: clampedScore,
          minGpaRequired: minGpa,
          matchedReasons: matched,
          unmetReasons: unmet,
        ),
      );
    }

    // Urutkan: yang memenuhi syarat lebih dulu, lalu berdasarkan matchScore tertinggi
    results.sort((a, b) {
      if (a.isEligible != b.isEligible) return a.isEligible ? -1 : 1;
      return b.matchScore.compareTo(a.matchScore);
    });

    return results;
  }
}
