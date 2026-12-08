import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import '../../services/supabase_service.dart';
import '../../models/user_profile.dart';
import '../../models/student.dart';

class AuthState {
  final bool isLoading;
  final bool isDemoMode;
  final UserProfile? user;
  final Student? student;
  final String? errorMessage;
  final String? warningMessage;

  const AuthState({
    this.isLoading = false,
    this.isDemoMode = false,
    this.user,
    this.student,
    this.errorMessage,
    this.warningMessage,
  });

  bool get isAuthenticated => user != null;
  bool get isAdmin => user?.isAdmin ?? false;
  bool get isStudent => user?.isStudent ?? false;

  AuthState copyWith({
    bool? isLoading,
    bool? isDemoMode,
    UserProfile? user,
    Student? student,
    String? errorMessage,
    String? warningMessage,
    bool clearUser = false,
  }) {
    return AuthState(
      isLoading: isLoading ?? this.isLoading,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      user: clearUser ? null : (user ?? this.user),
      student: clearUser ? null : (student ?? this.student),
      errorMessage: errorMessage,
      warningMessage: warningMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final SupabaseService _service;
  StreamSubscription<dynamic>? _authSub;
  bool _isSigningIn = false;

  AuthNotifier(this._service) : super(const AuthState()) {
    _init();
  }

  Future<void> _init() async {
    state = state.copyWith(isLoading: true);
    try {
      await _service.ensureInitialized();
      if (_service.isInitialized) {
        _subscribeAuthChanges();
        final authUser = _service.currentAuthUser;
        if (authUser != null) {
          await _loadAuthenticatedUser(authUser);
          return;
        }
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      debugPrint('Auth init error: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  void _subscribeAuthChanges() {
    _authSub?.cancel();
    final stream = _service.authStateChanges;
    if (stream == null) return;
    _authSub = stream.listen((authState) async {
      final event = authState.event;
      final session = authState.session;
      if (event == AuthChangeEvent.signedIn && session != null) {
        if (_isSigningIn) return;
        await _loadAuthenticatedUser(session.user);
      } else if (event == AuthChangeEvent.signedOut) {
        if (!state.isDemoMode) {
          state = const AuthState();
        }
      }
    });
  }

  Future<void> reinitializeSupabaseSession() async {
    await _init();
  }

  Future<void> _loadAuthenticatedUser(User authUser) async {
    final profile = await _service.ensureProfileForAuthUser(authUser);
    Student? student;
    String? warningMessage;
    if (profile != null && profile.isStudent) {
      final sync = await _service.ensureStudentProfileForAuthUser(
        authUser,
        profile: profile,
      );
      student = sync.student;
      warningMessage = sync.warningMessage;
    }
    state = state.copyWith(
      isLoading: false,
      isDemoMode: false,
      user: profile,
      student: student,
      warningMessage: warningMessage,
    );
  }

  Future<bool> signIn(String email, String password, {String? expectedRole}) async {
    if (!_service.isInitialized) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Supabase belum terhubung. Atur koneksi Supabase di menu Pengaturan atau gunakan Mode Demo.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    _isSigningIn = true;
    try {
      final res = await _service.signIn(email: email, password: password);
      final user = res.user;
      if (user == null) {
        throw Exception('Gagal masuk: Pengguna tidak ditemukan.');
      }

      final profile = await _service.ensureProfileForAuthUser(user);
      if (expectedRole != null && profile != null && profile.role != expectedRole) {
        await _service.signOut();
        throw Exception(
          'Akun ini terdaftar sebagai ${profile.role == "admin" ? "Administrator" : "Mahasiswa"}, bukan $expectedRole.',
        );
      }

      Student? student;
      String? warningMessage;
      if (profile != null && profile.isStudent) {
        final sync = await _service.ensureStudentProfileForAuthUser(
          user,
          profile: profile,
        );
        student = sync.student;
        warningMessage = sync.warningMessage;
      }

      state = state.copyWith(
        isLoading: false,
        isDemoMode: false,
        user: profile,
        student: student,
        warningMessage: warningMessage,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    } finally {
      _isSigningIn = false;
    }
  }

  Future<bool> signInWithGoogle() async {
    if (!_service.isInitialized) {
      state = state.copyWith(
        errorMessage: 'Hubungkan Supabase terlebih dahulu sebelum menggunakan Google Login.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final launched = await _service.signInWithGoogle();
      if (!launched) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Gagal membuka halaman Google Login.',
        );
        return false;
      }
      // Pada web/mobile OAuth, sesi masuk via callback & listener onAuthStateChange
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Google Login gagal: ${e.toString().replaceAll("Exception: ", "")}',
      );
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required Map<String, dynamic> studentMeta,
  }) async {
    if (!_service.isInitialized) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Supabase belum terhubung. Lengkapi konfigurasi Supabase terlebih dahulu.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _service.signUp(
        email: email,
        password: password,
        fullName: fullName,
        studentMeta: studentMeta,
      );
      final user = res.user;
      if (user == null) throw Exception('Gagal registrasi akun.');

      // Jika sesi langsung aktif (email confirm off), muat profil mahasiswa
      if (res.session != null) {
        await _loadAuthenticatedUser(user);
      } else {
        state = state.copyWith(isLoading: false);
      }
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> refreshStudentProfile() async {
    final user = state.user;
    if (user == null || state.isDemoMode || !_service.isInitialized) return;
    final student = await _service.getCurrentStudent(user.id);
    state = state.copyWith(student: student);
  }

  void updateLocalStudent(Student updated) {
    state = state.copyWith(student: updated);
  }

  Future<void> signOut() async {
    if (!state.isDemoMode && _service.isInitialized) {
      await _service.signOut();
    }
    state = const AuthState();
  }

  void setDemoUser({
    required String id,
    required String name,
    required String email,
    required String role,
    String? nim,
    double gpa = 3.75,
    int semester = 5,
    double parentIncome = 3000000,
  }) {
    final profile = UserProfile(
      id: id,
      fullName: name,
      role: role,
    );

    Student? student;
    if (role == 'student') {
      student = Student(
        id: 'STD-$id',
        profileId: id,
        nim: nim ?? '220101001',
        faculty: 'Teknologi Informasi',
        studyProgram: 'Teknik Informatika',
        semester: semester,
        gpa: gpa,
        parentIncome: parentIncome,
        dependentsCount: 3,
        economicCondition: 'Membutuhkan bantuan pendidikan',
        achievements: 'Finalis Kompetisi Inovasi Kampus',
        organization: 'Himpunan Mahasiswa Informatika',
        profile: profile,
      );
    }

    state = state.copyWith(
      user: profile,
      student: student,
      isDemoMode: true,
      isLoading: false,
      errorMessage: null,
    );
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(SupabaseService.instance);
});
