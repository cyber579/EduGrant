import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/supabase_config.dart';
import '../models/user_profile.dart';
import '../models/student.dart';
import '../models/scholarship.dart';
import '../models/registration.dart';
import '../models/document.dart';
import '../models/score.dart';
import '../models/vault_document.dart';

class ConnectionCheckResult {
  final bool ok;
  final String status; // connected, unconfigured, schema_missing, auth_failed, permission_denied, connection_failed
  final String label;
  final String message;

  const ConnectionCheckResult({
    required this.ok,
    required this.status,
    required this.label,
    required this.message,
  });
}

class StudentProfileSyncResult {
  final Student? student;
  final String? warningMessage;

  const StudentProfileSyncResult({
    this.student,
    this.warningMessage,
  });
}

/// Service Terpusat Supabase EduGrant
/// Mengelola Auth (Email & Google OAuth), PostgreSQL, Private Storage, dan Vault.
class SupabaseService {
  static final SupabaseService instance = SupabaseService._internal();
  SupabaseService._internal();

  bool _isInitialized = false;
  Future<bool>? _initFuture;
  String? _lastInitError;
  final Map<String, Future<StudentProfileSyncResult>> _pendingStudentSyncs = {};

  bool get isInitialized => _isInitialized && SupabaseConfig.isConfigured;
  String? get lastInitError => _lastInitError;

  SupabaseClient get client {
    if (!_isInitialized) {
      throw StateError(
        'Koneksi Supabase belum siap. Periksa koneksi internet Anda lalu coba lagi.',
      );
    }
    return Supabase.instance.client;
  }

  Future<bool> ensureInitialized() async {
    if (!SupabaseConfig.isConfigured) {
      _isInitialized = false;
      _lastInitError = 'Konfigurasi Supabase belum lengkap atau tidak valid.';
      return false;
    }

    try {
      Supabase.instance.client;
      _isInitialized = true;
      _lastInitError = null;
      return true;
    } catch (_) {
      final ongoing = _initFuture;
      if (ongoing != null) {
        return await ongoing;
      }

      final future = _initializeClient();
      _initFuture = future;
      try {
        return await future;
      } finally {
        _initFuture = null;
      }
    }
  }

  Future<bool> _initializeClient() async {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      _isInitialized = true;
      _lastInitError = null;
      return true;
    } catch (e) {
      debugPrint('Supabase init error: $e');
      _isInitialized = false;
      _lastInitError = e.toString();
      return false;
    }
  }

  Future<ConnectionCheckResult> testConnection() async {
    if (!SupabaseConfig.isConfigured) {
      return const ConnectionCheckResult(
        ok: false,
        status: 'unconfigured',
        label: 'Belum Dikonfigurasi',
        message: 'Project URL atau Publishable Key belum diisi.',
      );
    }

    final ready = await ensureInitialized();
    if (!ready) {
      return const ConnectionCheckResult(
        ok: false,
        status: 'init_failed',
        label: 'Gagal Inisialisasi',
        message: 'Client Supabase gagal diinisialisasi.',
      );
    }

    try {
      final data = await client
          .from('scholarship_programs')
          .select('id, code, name, status')
          .limit(3);
      return ConnectionCheckResult(
        ok: true,
        status: 'connected',
        label: 'Terhubung (Live)',
        message: 'Koneksi PostgreSQL Supabase aktif (${(data as List).length} sampel program terbaca).',
      );
    } on PostgrestException catch (e) {
      final msg = e.message.toLowerCase();
      if (e.code == '42P01' || msg.contains('does not exist')) {
        return const ConnectionCheckResult(
          ok: false,
          status: 'schema_missing',
          label: 'Tabel Belum Ada',
          message: 'Koneksi aktif, namun migrasi SQL belum dijalankan di Supabase.',
        );
      }
      if (e.code == '42501' || msg.contains('permission denied') || msg.contains('row-level security')) {
        return const ConnectionCheckResult(
          ok: false,
          status: 'permission_denied',
          label: 'Ditolak RLS',
          message: 'Query ditolak oleh kebijakan RLS. Pastikan 002_rls_policies.sql telah dijalankan.',
        );
      }
      if (msg.contains('api key') || msg.contains('jwt') || e.code == 'PGRST301') {
        return const ConnectionCheckResult(
          ok: false,
          status: 'auth_failed',
          label: 'Key Tidak Valid',
          message: 'Publishable / Anon Key ditolak oleh Supabase.',
        );
      }
      return ConnectionCheckResult(
        ok: false,
        status: 'request_failed',
        label: 'Query Gagal',
        message: e.message,
      );
    } catch (e) {
      return ConnectionCheckResult(
        ok: false,
        status: 'connection_failed',
        label: 'Koneksi Gagal',
        message: e.toString(),
      );
    }
  }

  // ===========================================================================
  // 1. AUTENTIKASI, GOOGLE OAUTH, & PROFIL
  // ===========================================================================

  User? get currentAuthUser => _isInitialized ? client.auth.currentUser : null;
  Session? get currentSession => _isInitialized ? client.auth.currentSession : null;
  Stream<AuthState>? get authStateChanges =>
      _isInitialized ? client.auth.onAuthStateChange : null;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Google OAuth Login melalui Supabase Auth (Android Deep Link & Web Origin)
  Future<bool> signInWithGoogle() async {
    final redirectTo = kIsWeb
        ? Uri.base.origin
        : SupabaseConfig.androidOAuthRedirect;

    return await client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
      authScreenLaunchMode:
          kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
  }

  int _parseInt(dynamic val, int fallback) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString().trim() ?? '') ?? fallback;
  }

  double _parseDouble(dynamic val, double fallback) {
    if (val is double) return val;
    if (val is num) return val.toDouble();
    return double.tryParse(val?.toString().trim() ?? '') ?? fallback;
  }

  Map<String, dynamic>? _buildStudentProfilePayload(Map<String, dynamic>? meta) {
    if (meta == null) return null;
    final nim = meta['nim']?.toString().trim() ?? '';
    if (nim.isEmpty) return null;

    final rawGender = meta['gender']?.toString().trim();
    final gender = (rawGender == 'Laki-laki' || rawGender == 'Perempuan')
        ? rawGender
        : 'Laki-laki';

    final semester = _parseInt(meta['semester'], 1).clamp(1, 14);
    final gpa = _parseDouble(meta['gpa'], 3.50).clamp(0.0, 4.0);
    final parentIncome = _parseDouble(meta['parent_income'], 3000000);
    final dependentsCount = _parseInt(meta['dependents_count'], 2);

    return {
      'nim': nim,
      'faculty': (meta['faculty']?.toString().trim().isNotEmpty ?? false)
          ? meta['faculty'].toString().trim()
          : 'Teknologi Informasi',
      'study_program': (meta['study_program']?.toString().trim().isNotEmpty ?? false)
          ? meta['study_program'].toString().trim()
          : 'Teknik Informatika',
      'semester': semester,
      'gpa': gpa,
      'phone': meta['phone']?.toString() ?? '',
      'gender': gender,
      'address': meta['address']?.toString() ?? '',
      'parent_income': parentIncome < 0 ? 0.0 : parentIncome,
      'dependents_count': dependentsCount < 1 ? 1 : dependentsCount,
      'economic_condition': (meta['economic_condition']?.toString().trim().isNotEmpty ?? false)
          ? meta['economic_condition'].toString().trim()
          : 'Membutuhkan bantuan pendidikan',
      'organization': meta['organization']?.toString() ?? '',
      'achievements': meta['achievements']?.toString() ?? '',
    };
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    Map<String, dynamic>? studentMeta,
  }) async {
    final normalizedStudentData = _buildStudentProfilePayload(studentMeta);
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: SupabaseConfig.emailRedirectUrl,
      data: {
        'full_name': fullName.trim(),
        'nim': normalizedStudentData?['nim'] ?? (studentMeta?['nim']?.toString().trim() ?? ''),
        if (normalizedStudentData != null) ...normalizedStudentData,
      },
    );

    final user = response.user;
    // Jangan INSERT ke public.students jika response.session == null (email belum dikonfirmasi),
    // karena request masih berstatus anon dan akan ditolak policy RLS students_insert_own (42501).
    if (response.session != null && user != null && normalizedStudentData != null) {
      await ensureStudentProfileForAuthUser(
        user,
        profile: UserProfile(
          id: user.id,
          fullName: fullName.trim(),
          role: 'student',
        ),
        fallbackMeta: normalizedStudentData,
      );
    }

    return response;
  }

  /// Pastikan mahasiswa (role == 'student') dengan session aktif memiliki baris public.students.
  /// Idempotent: memeriksa profil existing, mencegah duplikasi request paralel, dan memakai user_metadata.
  Future<StudentProfileSyncResult> ensureStudentProfileForAuthUser(
    User authUser, {
    required UserProfile profile,
    Map<String, dynamic>? fallbackMeta,
  }) async {
    if (!_isInitialized ||
        currentSession == null ||
        currentAuthUser?.id != authUser.id ||
        !profile.isStudent) {
      return const StudentProfileSyncResult();
    }

    final inflight = _pendingStudentSyncs[authUser.id];
    if (inflight != null) {
      return await inflight;
    }

    final future = _syncStudentProfileForAuthUser(
      authUser,
      profile: profile,
      fallbackMeta: fallbackMeta,
    );
    _pendingStudentSyncs[authUser.id] = future;
    try {
      return await future;
    } finally {
      _pendingStudentSyncs.remove(authUser.id);
    }
  }

  Future<StudentProfileSyncResult> _syncStudentProfileForAuthUser(
    User authUser, {
    required UserProfile profile,
    Map<String, dynamic>? fallbackMeta,
  }) async {
    final existing = await getCurrentStudent(profile.id);
    if (existing != null) {
      return StudentProfileSyncResult(student: existing);
    }

    final payload = _buildStudentProfilePayload(authUser.userMetadata) ??
        _buildStudentProfilePayload(fallbackMeta);
    if (payload == null) {
      return const StudentProfileSyncResult();
    }

    try {
      final created = await upsertStudentProfile(
        profileId: profile.id,
        data: payload,
      );
      return StudentProfileSyncResult(student: created);
    } on PostgrestException catch (e) {
      debugPrint('ensureStudentProfileForAuthUser PostgrestException: ${e.code} ${e.message}');
      final lower = e.message.toLowerCase();
      if (e.code == '23505' || lower.contains('nim')) {
        return const StudentProfileSyncResult(
          warningMessage:
              'Akun aktif, namun NIM sudah terdaftar pada akun lain sehingga profil mahasiswa belum tersimpan.',
        );
      }
      return StudentProfileSyncResult(
        warningMessage:
            'Akun aktif, namun profil mahasiswa gagal dibuat otomatis (${e.message}). Anda dapat melengkapinya saat mendaftar beasiswa.',
      );
    } catch (e) {
      debugPrint('ensureStudentProfileForAuthUser error: $e');
      return const StudentProfileSyncResult(
        warningMessage:
            'Akun aktif, namun profil mahasiswa gagal dibuat otomatis. Anda dapat melengkapinya saat mendaftar beasiswa.',
      );
    }
  }

  /// Pastikan user OAuth pertama kali memiliki baris pada public.profiles (role='student')
  Future<UserProfile?> ensureProfileForAuthUser(User authUser) async {
    var profile = await getProfile(authUser.id);
    if (profile != null) return profile;

    final meta = authUser.userMetadata ?? {};
    final fullName = (meta['full_name'] ?? meta['name'] ?? authUser.email?.split('@').first ?? 'Mahasiswa').toString();

    try {
      await client.from('profiles').upsert({
        'id': authUser.id,
        'full_name': fullName,
        'role': 'student', // Selalu student, tidak pernah auto-admin
      }, onConflict: 'id');
      profile = await getProfile(authUser.id);
    } catch (e) {
      debugPrint('ensureProfileForAuthUser warning: $e');
    }

    return profile ?? UserProfile(id: authUser.id, fullName: fullName, role: 'student');
  }

  Future<void> signOut() async {
    if (_isInitialized) {
      await client.auth.signOut();
    }
  }

  Future<UserProfile?> getProfile(String userId) async {
    if (!_isInitialized) return null;
    try {
      final data = await client.from('profiles').select().eq('id', userId).maybeSingle();
      if (data == null) return null;
      return UserProfile.fromJson(data);
    } catch (e) {
      debugPrint('Error getProfile: $e');
      return null;
    }
  }

  Future<Student?> getCurrentStudent(String profileId) async {
    if (!_isInitialized) return null;
    try {
      final data = await client
          .from('students')
          .select('*, profiles(*)')
          .eq('profile_id', profileId)
          .maybeSingle();
      if (data == null) return null;
      return Student.fromJson(data);
    } catch (e) {
      debugPrint('Error getCurrentStudent: $e');
      return null;
    }
  }

  Future<Student> upsertStudentProfile({
    required String profileId,
    required Map<String, dynamic> data,
    String? fullName,
  }) async {
    if (fullName != null && fullName.trim().isNotEmpty) {
      await client
          .from('profiles')
          .update({'full_name': fullName.trim()})
          .eq('id', profileId);
    }

    final payload = <String, dynamic>{
      'profile_id': profileId,
      ...data,
    };

    final existing = await client
        .from('students')
        .select('id')
        .eq('profile_id', profileId)
        .maybeSingle();

    Map<String, dynamic> row;
    if (existing != null) {
      row = await client
          .from('students')
          .update(payload)
          .eq('id', existing['id'] as String)
          .select('*, profiles(*)')
          .single();
    } else {
      row = await client
          .from('students')
          .upsert(payload, onConflict: 'profile_id')
          .select('*, profiles(*)')
          .single();
    }
    return Student.fromJson(row);
  }

  // ===========================================================================
  // 2. PROGRAM BEASISWA & PERSYARATAN
  // ===========================================================================

  Future<List<ScholarshipProgram>> listScholarships({String? statusFilter}) async {
    if (!_isInitialized) return [];
    var query = client.from('scholarship_programs').select('''
      *,
      scholarship_requirements (*),
      required_documents (*),
      criteria (*)
    ''');

    if (statusFilter != null) {
      query = query.eq('status', statusFilter);
    }

    final data = await query.order('created_at', ascending: false);
    return (data as List<dynamic>)
        .map((e) => ScholarshipProgram.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ScholarshipProgram?> getScholarshipById(String id) async {
    if (!_isInitialized) return null;
    final data = await client.from('scholarship_programs').select('''
      *,
      scholarship_requirements (*),
      required_documents (*),
      criteria (*)
    ''').eq('id', id).maybeSingle();

    if (data == null) return null;
    return ScholarshipProgram.fromJson(data);
  }

  Future<ScholarshipProgram> createScholarship({
    required Map<String, dynamic> programData,
    List<String> requirements = const [],
    List<Map<String, dynamic>> requiredDocs = const [],
    List<Map<String, dynamic>> criteria = const [],
  }) async {
    // Coba sertakan program_scope & external_url; jika kolom belum dimigrasi (006), retry tanpa kolom tersebut
    Map<String, dynamic> progRes;
    try {
      progRes = await client.from('scholarship_programs').insert(programData).select().single();
    } on PostgrestException catch (e) {
      if (e.message.contains('program_scope') || e.message.contains('external_url')) {
        final fallbackPayload = Map<String, dynamic>.from(programData)
          ..remove('program_scope')
          ..remove('external_url');
        progRes = await client.from('scholarship_programs').insert(fallbackPayload).select().single();
      } else {
        rethrow;
      }
    }

    final progId = progRes['id'] as String;
    await _syncScholarshipChildren(
      progId: progId,
      requirements: requirements,
      requiredDocs: requiredDocs,
      criteria: criteria,
    );

    return await getScholarshipById(progId) ?? ScholarshipProgram.fromJson(progRes);
  }

  Future<ScholarshipProgram> updateScholarship({
    required String id,
    required Map<String, dynamic> programData,
    List<String>? requirements,
    List<Map<String, dynamic>>? requiredDocs,
    List<Map<String, dynamic>>? criteria,
  }) async {
    Map<String, dynamic> progRes;
    try {
      progRes = await client
          .from('scholarship_programs')
          .update(programData)
          .eq('id', id)
          .select()
          .single();
    } on PostgrestException catch (e) {
      if (e.message.contains('program_scope') || e.message.contains('external_url')) {
        final fallbackPayload = Map<String, dynamic>.from(programData)
          ..remove('program_scope')
          ..remove('external_url');
        progRes = await client
            .from('scholarship_programs')
            .update(fallbackPayload)
            .eq('id', id)
            .select()
            .single();
      } else {
        rethrow;
      }
    }

    await _syncScholarshipChildren(
      progId: id,
      requirements: requirements,
      requiredDocs: requiredDocs,
      criteria: criteria,
    );

    return await getScholarshipById(id) ?? ScholarshipProgram.fromJson(progRes);
  }

  Future<void> _syncScholarshipChildren({
    required String progId,
    List<String>? requirements,
    List<Map<String, dynamic>>? requiredDocs,
    List<Map<String, dynamic>>? criteria,
  }) async {
    if (requirements != null) {
      await client
          .from('scholarship_requirements')
          .delete()
          .eq('scholarship_program_id', progId);
      if (requirements.isNotEmpty) {
        final reqRows = requirements
            .where((r) => r.trim().isNotEmpty)
            .toList()
            .asMap()
            .entries
            .map((e) => {
                  'scholarship_program_id': progId,
                  'requirement_text': e.value.trim(),
                  'display_order': e.key + 1,
                })
            .toList();
        if (reqRows.isNotEmpty) {
          await client.from('scholarship_requirements').insert(reqRows);
        }
      }
    }

    if (requiredDocs != null && requiredDocs.isNotEmpty) {
      final docRows = requiredDocs.asMap().entries.map((e) => {
        'scholarship_program_id': progId,
        'doc_code': e.value['doc_code'] ?? 'doc-${e.key + 1}',
        'document_name': e.value['document_name'],
        'description': e.value['description'] ?? '',
        'is_required': e.value['is_required'] ?? true,
        'display_order': e.key + 1,
      }).toList();
      await client
          .from('required_documents')
          .upsert(docRows, onConflict: 'scholarship_program_id, doc_code');
    }

    if (criteria != null && criteria.isNotEmpty) {
      final critRows = criteria.asMap().entries.map((e) => {
        'scholarship_program_id': progId,
        'code': e.value['code'],
        'name': e.value['name'],
        'weight': e.value['weight'],
        'description': e.value['description'] ?? '',
        'display_order': e.key + 1,
      }).toList();
      await client
          .from('criteria')
          .upsert(critRows, onConflict: 'scholarship_program_id, code');
    }
  }

  // ===========================================================================
  // 3. PENDAFTARAN MAHASISWA
  // ===========================================================================

  Future<Registration?> getRegistrationByStudent(String studentId) async {
    if (!_isInitialized) return null;
    final data = await client.from('registrations').select('''
      *,
      scholarship_programs (
        *,
        required_documents (*),
        criteria (*),
        scholarship_requirements (*)
      ),
      uploaded_documents (
        *,
        required_documents (*),
        document_verifications (*, profiles(full_name))
      ),
      results (*)
    ''').eq('student_id', studentId).order('created_at', ascending: false).limit(1).maybeSingle();

    if (data == null) return null;
    return Registration.fromJson(data);
  }

  Future<List<Registration>> listStudentRegistrations(String studentId) async {
    if (!_isInitialized) return [];
    final data = await client.from('registrations').select('''
      *,
      scholarship_programs (
        *,
        required_documents (*),
        criteria (*)
      ),
      uploaded_documents (
        *,
        required_documents (*)
      ),
      results (*)
    ''').eq('student_id', studentId).order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => Registration.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Registration>> listRegistrations({String? scholarshipId, String? status}) async {
    if (!_isInitialized) return [];
    var query = client.from('registrations').select('''
      *,
      students (*, profiles(*)),
      scholarship_programs (
        *,
        required_documents (*),
        criteria (*)
      ),
      uploaded_documents (
        *,
        required_documents (*)
      ),
      results (*)
    ''');

    if (scholarshipId != null) {
      query = query.eq('scholarship_program_id', scholarshipId);
    }
    if (status != null) {
      query = query.eq('status', status);
    }

    final data = await query.order('submitted_at', ascending: false);
    return (data as List<dynamic>)
        .map((e) => Registration.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Registration> submitRegistration({
    required String studentId,
    required String scholarshipProgramId,
  }) async {
    // 1. Anti-Duplicate Check
    final existing = await client
        .from('registrations')
        .select('id, registration_number')
        .eq('student_id', studentId)
        .eq('scholarship_program_id', scholarshipProgramId)
        .maybeSingle();

    if (existing != null) {
      throw Exception(
        'Anda sudah pernah mendaftar pada program beasiswa ini (No: ${existing['registration_number']}).',
      );
    }

    // 2. Generate Registration Number EDUG/YYYY/XXXX
    final year = DateTime.now().year;
    final randomDigits = 1000 + (DateTime.now().millisecondsSinceEpoch % 9000);
    final regNumber = 'EDUG/$year/$randomDigits';

    final data = await client.from('registrations').insert({
      'student_id': studentId,
      'scholarship_program_id': scholarshipProgramId,
      'registration_number': regNumber,
      'status': 'submitted',
      'administration_status': 'Menunggu Verifikasi Administrasi',
      'admin_notes': 'Pendaftaran baru dikirim. Menunggu verifikasi berkas oleh panitia.',
    }).select().single();

    return Registration.fromJson(data);
  }

  // ===========================================================================
  // 4. STORAGE, DOKUMEN PERSYARATAN, & VAULT REUSABLE
  // ===========================================================================

  Future<UploadedDocument> uploadDocument({
    required String registrationId,
    required String requiredDocId,
    required String userAuthId,
    required String fileName,
    required Uint8List fileBytes,
    required String mimeType,
  }) async {
    const maxBytes = 5 * 1024 * 1024;
    if (fileBytes.length > maxBytes) {
      throw Exception(
        'Ukuran file (${(fileBytes.length / (1024 * 1024)).toStringAsFixed(2)} MB) melebihi batas 5.0 MB.',
      );
    }

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath =
        '$userAuthId/$registrationId/$requiredDocId/${DateTime.now().millisecondsSinceEpoch}_$safeName';

    await client.storage.from(SupabaseConfig.storageBucket).uploadBinary(
      storagePath,
      fileBytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: true),
    );

    final docData = await client.from('uploaded_documents').upsert({
      'registration_id': registrationId,
      'required_document_id': requiredDocId,
      'storage_path': storagePath,
      'original_filename': fileName,
      'mime_type': mimeType,
      'file_size_bytes': fileBytes.length,
      'status': 'pending',
      'admin_notes': null,
      'uploaded_at': DateTime.now().toIso8601String(),
    }, onConflict: 'registration_id, required_document_id').select().single();

    return UploadedDocument.fromJson(docData);
  }

  /// Menyambungkan dokumen dari Vault Mahasiswa langsung ke pendaftaran (tanpa re-upload fisik)
  Future<UploadedDocument> attachVaultDocumentToRegistration({
    required String registrationId,
    required String requiredDocId,
    required VaultDocument vaultDoc,
  }) async {
    final docData = await client.from('uploaded_documents').upsert({
      'registration_id': registrationId,
      'required_document_id': requiredDocId,
      'storage_path': vaultDoc.storagePath,
      'original_filename': vaultDoc.originalFilename,
      'mime_type': vaultDoc.mimeType,
      'file_size_bytes': vaultDoc.fileSizeBytes,
      'status': 'pending',
      'admin_notes': null,
      'uploaded_at': DateTime.now().toIso8601String(),
    }, onConflict: 'registration_id, required_document_id').select().single();

    return UploadedDocument.fromJson(docData);
  }

  Future<List<VaultDocument>> listVaultDocuments(String studentId) async {
    if (!_isInitialized) return [];
    try {
      final data = await client
          .from('student_document_vault')
          .select()
          .eq('student_id', studentId)
          .order('updated_at', ascending: false);
      return (data as List<dynamic>)
          .map((e) => VaultDocument.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('listVaultDocuments info (pastikan migrasi 006 dijalankan): $e');
      return [];
    }
  }

  Future<VaultDocument> uploadVaultDocument({
    required String studentId,
    required String userAuthId,
    required String docCode,
    required String documentName,
    required String fileName,
    required Uint8List fileBytes,
    required String mimeType,
  }) async {
    const maxBytes = 5 * 1024 * 1024;
    if (fileBytes.length > maxBytes) {
      throw Exception('Ukuran berkas melebihi batas maksimal 5.0 MB.');
    }

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath =
        '$userAuthId/vault/$docCode/${DateTime.now().millisecondsSinceEpoch}_$safeName';

    await client.storage.from(SupabaseConfig.storageBucket).uploadBinary(
      storagePath,
      fileBytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: true),
    );

    final row = await client.from('student_document_vault').upsert({
      'student_id': studentId,
      'doc_code': docCode,
      'document_name': documentName,
      'storage_path': storagePath,
      'original_filename': fileName,
      'mime_type': mimeType,
      'file_size_bytes': fileBytes.length,
    }, onConflict: 'student_id, doc_code').select().single();

    return VaultDocument.fromJson(row);
  }

  Future<String?> getSignedUrl(String storagePath, {int expiresIn = 180}) async {
    if (!_isInitialized || storagePath.isEmpty) return null;
    try {
      return await client.storage
          .from(SupabaseConfig.storageBucket)
          .createSignedUrl(storagePath, expiresIn);
    } catch (e) {
      debugPrint('Error getSignedUrl: $e');
      return null;
    }
  }

  Future<void> verifyDocument({
    required String uploadedDocId,
    required String decision,
    required String notes,
    required String reviewerProfileId,
  }) async {
    if (decision == 'revision_required' && notes.trim().isEmpty) {
      throw Exception('Catatan perbaikan wajib diisi jika meminta revisi dokumen.');
    }

    await client.from('document_verifications').insert({
      'uploaded_document_id': uploadedDocId,
      'reviewer_id': reviewerProfileId,
      'decision': decision,
      'notes': notes.trim(),
    });

    await client.from('uploaded_documents').update({
      'status': decision,
      'admin_notes': notes.trim(),
    }).eq('id', uploadedDocId);
  }

  // ===========================================================================
  // 5. SCORING & HASIL SELEKSI
  // ===========================================================================

  Future<List<Score>> getScores(String registrationId) async {
    if (!_isInitialized) return [];
    try {
      final data = await client
          .from('scores')
          .select('*, criteria(*)')
          .eq('registration_id', registrationId);
      return (data as List<dynamic>)
          .map((e) => Score.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error getScores: $e');
      return [];
    }
  }

  Future<Map<String, List<Score>>> getScoresForRegistrations(List<String> regIds) async {
    if (!_isInitialized || regIds.isEmpty) return {};
    try {
      final data = await client
          .from('scores')
          .select('*, criteria(*)')
          .inFilter('registration_id', regIds);
      final map = <String, List<Score>>{};
      for (final row in (data as List<dynamic>)) {
        final s = Score.fromJson(row as Map<String, dynamic>);
        map.putIfAbsent(s.registrationId, () => []).add(s);
      }
      return map;
    } catch (e) {
      debugPrint('Error getScoresForRegistrations: $e');
      return {};
    }
  }

  Future<double> saveScores({
    required String registrationId,
    required Map<String, double> scoresByCriteria,
    required String evaluatorProfileId,
    String? generalNotes,
  }) async {
    final reg = await client
        .from('registrations')
        .select('status, scholarship_program_id')
        .eq('id', registrationId)
        .single();
    final status = reg['status'] as String;

    if (status != 'administration_verified' &&
        status != 'accepted' &&
        status != 'in_selection') {
      throw Exception(
        'Pendaftaran ini belum lolos verifikasi administrasi seluruh dokumen wajib.',
      );
    }

    final progId = reg['scholarship_program_id'] as String;
    final criteria = await client
        .from('criteria')
        .select()
        .eq('scholarship_program_id', progId);

    double weightedSum = 0;
    double totalWeight = 0;

    for (final crit in criteria) {
      final critId = crit['id'] as String;
      final weight = (crit['weight'] as num).toDouble();
      final rawScore = (scoresByCriteria[critId] ?? 0.0).clamp(0.0, 100.0);
      final weightedScore = (rawScore * weight) / 100.0;

      weightedSum += weightedScore;
      totalWeight += weight;

      await client.from('scores').upsert({
        'registration_id': registrationId,
        'criterion_id': critId,
        'raw_score': rawScore,
        'weighted_score': weightedScore,
        'evaluator_id': evaluatorProfileId,
        'notes': generalNotes,
      }, onConflict: 'registration_id, criterion_id');
    }

    final finalScore = totalWeight > 0 ? ((weightedSum * 100.0) / totalWeight) : 0.0;

    if (status == 'administration_verified') {
      await client
          .from('registrations')
          .update({'status': 'in_selection'})
          .eq('id', registrationId);
    }

    return double.parse(finalScore.toStringAsFixed(2));
  }

  Future<void> publishDecision({
    required String registrationId,
    required double finalScore,
    required int rank,
    required String decision,
    required String? letterNumber,
    required String? congratulationNote,
    required String? disbursementSchedule,
    required String adminProfileId,
  }) async {
    await client.from('results').upsert({
      'registration_id': registrationId,
      'final_score': finalScore,
      'rank': rank,
      'decision': decision,
      'letter_number': letterNumber,
      'congratulation_note': congratulationNote,
      'disbursement_schedule': disbursementSchedule,
      'decided_by': adminProfileId,
      'published_at': decision == 'menunggu' ? null : DateTime.now().toIso8601String(),
    }, onConflict: 'registration_id');

    if (decision == 'lolos' || decision == 'tidak_lolos') {
      final regStatus = decision == 'lolos' ? 'accepted' : 'rejected';
      await client
          .from('registrations')
          .update({'status': regStatus})
          .eq('id', registrationId);
    }
  }

  // ===========================================================================
  // 6. METRIK LIVE DASHBOARD ADMIN
  // ===========================================================================

  Future<Map<String, int>> getAdminStatistics() async {
    if (!_isInitialized) {
      return {
        'totalScholarships': 0,
        'totalRegistrations': 0,
        'docPending': 0,
        'docRevision': 0,
        'docVerified': 0,
        'eligibleApplicants': 0,
        'totalAccepted': 0,
      };
    }

    try {
      final totalScholarships = await client.from('scholarship_programs').count();
      final totalRegistrations = await client.from('registrations').count();
      final docs = await client.from('uploaded_documents').select('status');
      final eligible = await client
          .from('registrations')
          .count(CountOption.exact)
          .inFilter('status', ['administration_verified', 'in_selection', 'accepted']);
      final totalAccepted = await client
          .from('results')
          .count(CountOption.exact)
          .eq('decision', 'lolos');

      int pending = 0;
      int revision = 0;
      int verified = 0;

      for (final d in (docs as List<dynamic>)) {
        final s = d['status'] as String?;
        if (s == 'pending') pending++;
        if (s == 'revision_required') revision++;
        if (s == 'verified') verified++;
      }

      return {
        'totalScholarships': totalScholarships,
        'totalRegistrations': totalRegistrations,
        'docPending': pending,
        'docRevision': revision,
        'docVerified': verified,
        'eligibleApplicants': eligible,
        'totalAccepted': totalAccepted,
      };
    } catch (e) {
      debugPrint('Error getAdminStatistics: $e');
      return {
        'totalScholarships': 0,
        'totalRegistrations': 0,
        'docPending': 0,
        'docRevision': 0,
        'docVerified': 0,
        'eligibleApplicants': 0,
        'totalAccepted': 0,
      };
    }
  }
}
