import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/dashboard/student_dashboard_screen.dart';
import '../../features/dashboard/admin_dashboard_screen.dart';
import '../../features/scholarships/scholarship_list_screen.dart';
import '../../features/scholarships/scholarship_detail_screen.dart';
import '../../features/scholarships/admin_scholarship_form_screen.dart';
import '../../features/recommendations/recommendations_screen.dart';
import '../../features/notifications/deadline_notifications_screen.dart';
import '../../features/registration/stepper_registration_screen.dart';
import '../../features/registration/application_status_screen.dart';
import '../../features/documents/document_hub_screen.dart';
import '../../features/documents/document_vault_screen.dart';
import '../../features/verification/admin_applicants_screen.dart';
import '../../features/verification/admin_document_verification_screen.dart';
import '../../features/selection/admin_scoring_screen.dart';
import '../../features/results/student_result_screen.dart';
import '../../features/results/admin_results_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen<AuthState>(authProvider, (previous, next) {
    if (previous?.isAuthenticated != next.isAuthenticated ||
        previous?.isAdmin != next.isAdmin) {
      refreshNotifier.refresh();
    }
  });

  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final path = state.uri.path;
      final isAuthRoute = path == '/login' || path == '/register';
      final isAdminRoute = path.startsWith('/admin-');

      if (!authState.isAuthenticated) {
        return isAuthRoute ? null : '/login';
      }

      if (isAuthRoute) {
        return authState.isAdmin ? '/admin-dashboard' : '/student-dashboard';
      }

      if (isAdminRoute && !authState.isAdmin) {
        return '/student-dashboard';
      }

      final isStudentOnlyRoute = path == '/student-dashboard' ||
          path == '/recommendations' ||
          path == '/notifications' ||
          path == '/application' ||
          path == '/documents' ||
          path == '/document-vault' ||
          path == '/application-status' ||
          path == '/result';

      if (isStudentOnlyRoute && authState.isAdmin) {
        return '/admin-dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // Student Portal Routes
      GoRoute(
        path: '/student-dashboard',
        builder: (context, state) => const StudentDashboardScreen(),
      ),
      GoRoute(
        path: '/scholarships',
        builder: (context, state) => const ScholarshipListScreen(),
      ),
      GoRoute(
        path: '/scholarship-detail/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ScholarshipDetailScreen(scholarshipId: id);
        },
      ),
      GoRoute(
        path: '/recommendations',
        builder: (context, state) => const RecommendationsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const DeadlineNotificationsScreen(),
      ),
      GoRoute(
        path: '/application',
        builder: (context, state) {
          final scholarshipId = state.uri.queryParameters['scholarshipId'];
          return StepperRegistrationScreen(scholarshipId: scholarshipId);
        },
      ),
      GoRoute(
        path: '/documents',
        builder: (context, state) => const DocumentHubScreen(),
      ),
      GoRoute(
        path: '/document-vault',
        builder: (context, state) => const DocumentVaultScreen(),
      ),
      GoRoute(
        path: '/application-status',
        builder: (context, state) => const ApplicationStatusScreen(),
      ),
      GoRoute(
        path: '/result',
        builder: (context, state) => const StudentResultScreen(),
      ),

      // Administrator Portal Routes
      GoRoute(
        path: '/admin-dashboard',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin-scholarships',
        builder: (context, state) => const ScholarshipListScreen(),
      ),
      GoRoute(
        path: '/admin-scholarship-new',
        builder: (context, state) => const AdminScholarshipFormScreen(),
      ),
      GoRoute(
        path: '/admin-scholarship-edit/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AdminScholarshipFormScreen(scholarshipId: id);
        },
      ),
      GoRoute(
        path: '/admin-applicants',
        builder: (context, state) => const AdminApplicantsScreen(),
      ),
      GoRoute(
        path: '/admin-documents',
        builder: (context, state) => const AdminDocumentVerificationScreen(),
      ),
      GoRoute(
        path: '/admin-scoring',
        builder: (context, state) => const AdminScoringScreen(),
      ),
      GoRoute(
        path: '/admin-results',
        builder: (context, state) => const AdminResultsScreen(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refreshNotifier.dispose();
  });

  return router;
});
