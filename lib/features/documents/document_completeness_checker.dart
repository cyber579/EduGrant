import '../../models/scholarship.dart';
import '../../models/document.dart';

class DocumentCompletenessItem {
  final RequiredDocument requirement;
  final UploadedDocument? uploaded;

  const DocumentCompletenessItem({
    required this.requirement,
    this.uploaded,
  });

  bool get isUploaded => uploaded != null;
  bool get isVerified => uploaded?.isVerified ?? false;
  bool get isRevisionRequired => uploaded?.isRevisionRequired ?? false;
  bool get isPending => uploaded?.isPending ?? false;
  bool get isMissing => uploaded == null;

  String get effectiveStatus {
    if (uploaded == null) return 'not_uploaded';
    return uploaded!.status;
  }
}

class DocumentCompletenessReport {
  final List<DocumentCompletenessItem> items;
  final int totalRequired;
  final int uploadedRequired;
  final int verifiedRequired;
  final int revisionCount;
  final int missingRequiredCount;
  final int totalOptional;
  final int uploadedOptional;

  const DocumentCompletenessReport({
    required this.items,
    required this.totalRequired,
    required this.uploadedRequired,
    required this.verifiedRequired,
    required this.revisionCount,
    required this.missingRequiredCount,
    required this.totalOptional,
    required this.uploadedOptional,
  });

  double get uploadCompletenessRatio =>
      totalRequired > 0 ? uploadedRequired / totalRequired : 1.0;

  double get verifiedCompletenessRatio =>
      totalRequired > 0 ? verifiedRequired / totalRequired : 1.0;

  bool get isAllRequiredUploaded => missingRequiredCount == 0 && totalRequired > 0;
  bool get isAllRequiredVerified => verifiedRequired == totalRequired && totalRequired > 0;
}

/// Pemeriksa Kelengkapan Dokumen Otomatis (Automated Document Completeness Checker).
/// Membaca dokumen persyaratan per program dan membandingkannya dengan berkas terunggah.
/// Tidak menggantikan keputusan verifikasi akhir oleh Administrator.
class DocumentCompletenessChecker {
  DocumentCompletenessChecker._();

  static DocumentCompletenessReport evaluate({
    required List<RequiredDocument> requiredDocuments,
    required List<UploadedDocument> uploadedDocuments,
  }) {
    final sortedReqs = [...requiredDocuments]
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final List<DocumentCompletenessItem> items = [];
    int totalRequired = 0;
    int uploadedRequired = 0;
    int verifiedRequired = 0;
    int revisionCount = 0;
    int missingRequired = 0;
    int totalOptional = 0;
    int uploadedOptional = 0;

    for (final req in sortedReqs) {
      UploadedDocument? match;
      for (final up in uploadedDocuments) {
        if (up.requiredDocumentId == req.id) {
          match = up;
          break;
        }
      }

      items.add(DocumentCompletenessItem(requirement: req, uploaded: match));

      if (req.isRequired) {
        totalRequired++;
        if (match == null) {
          missingRequired++;
        } else {
          uploadedRequired++;
          if (match.isVerified) verifiedRequired++;
          if (match.isRevisionRequired) revisionCount++;
        }
      } else {
        totalOptional++;
        if (match != null) {
          uploadedOptional++;
          if (match.isRevisionRequired) revisionCount++;
        }
      }
    }

    return DocumentCompletenessReport(
      items: items,
      totalRequired: totalRequired,
      uploadedRequired: uploadedRequired,
      verifiedRequired: verifiedRequired,
      revisionCount: revisionCount,
      missingRequiredCount: missingRequired,
      totalOptional: totalOptional,
      uploadedOptional: uploadedOptional,
    );
  }
}
