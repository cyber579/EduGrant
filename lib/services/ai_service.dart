import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/supabase_config.dart';
import 'supabase_service.dart';

class AiDocumentAnalysisResult {
  final String detectedDocumentType;
  final String summary;
  final List<String> completenessHints;
  final String confidenceNote;
  final String disclaimer;
  final String providerModel;

  const AiDocumentAnalysisResult({
    required this.detectedDocumentType,
    required this.summary,
    required this.completenessHints,
    required this.confidenceNote,
    required this.disclaimer,
    required this.providerModel,
  });

  factory AiDocumentAnalysisResult.fromJson(Map<String, dynamic> json) {
    return AiDocumentAnalysisResult(
      detectedDocumentType: json['detected_document_type'] as String? ?? 'Tidak teridentifikasi',
      summary: json['summary'] as String? ?? '-',
      completenessHints: (json['completeness_hints'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      confidenceNote: json['confidence_note'] as String? ?? 'Sedang',
      disclaimer: json['disclaimer'] as String? ??
          'Output AI bersifat pendukung dan dapat tidak akurat. Keputusan verifikasi akhir tetap ditentukan oleh Administrator.',
      providerModel: json['provider_model'] as String? ?? 'Gemini API (Edge Function)',
    );
  }
}

/// Service klien untuk memanggil backend AI API aman (Supabase Edge Function / Proxy).
/// Tidak pernah menyimpan atau mengirimkan AI API secret key dari Flutter frontend.
class AiService {
  static final AiService instance = AiService._internal();
  AiService._internal();

  Future<AiDocumentAnalysisResult> analyzeDocument({
    required String storagePath,
    required String expectedDocumentName,
    required String mimeType,
    required String fileName,
  }) async {
    final endpoint = SupabaseConfig.aiApiUrl;
    if (endpoint.isEmpty || !SupabaseService.instance.isInitialized) {
      throw Exception(
        'Layanan AI API memerlukan koneksi Supabase aktif dan Edge Function "analyze-document" yang telah di-deploy.',
      );
    }

    final session = SupabaseService.instance.currentSession;
    if (session == null) {
      throw Exception('Sesi pengguna diperlukan untuk mengakses layanan analisis AI.');
    }

    // Ambil Signed URL sementara (120 detik) agar Edge Function dapat membaca berkas privat tanpa mengekspos bucket
    final signedUrl = await SupabaseService.instance.getSignedUrl(
      storagePath,
      expiresIn: 120,
    );

    if (signedUrl == null || signedUrl.isEmpty) {
      throw Exception('Gagal membuat Signed URL sementara untuk analisis dokumen.');
    }

    final response = await http
        .post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
            'apikey': SupabaseConfig.publishableKey,
          },
          body: jsonEncode({
            'signed_url': signedUrl,
            'expected_document_name': expectedDocumentName,
            'mime_type': mimeType,
            'file_name': fileName,
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String msg = 'Status HTTP ${response.statusCode}';
      try {
        final errBody = jsonDecode(response.body);
        if (errBody is Map && errBody['error'] != null) {
          msg = errBody['error'].toString();
        }
      } catch (_) {}
      throw Exception('Analisis AI gagal: $msg');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return AiDocumentAnalysisResult.fromJson(decoded);
  }
}
