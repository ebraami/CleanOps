import 'package:clean_ops/features/auth/presentation/view/citizen_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/login_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_staff_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';

import 'package:clean_ops/features/auth/company_application/presentation/view/company_application_view.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/new_report_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/report_details_view.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/citizen_tickets_view.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';

import 'package:clean_ops/features/onboarding/presentation/view/onboarding_view.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/features/splash/presentation/view/splash_view.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

abstract class AppRouter {
  static const kSplashView = '/splash';
  static const kOnboardingView = '/onboarding';
  static const kLoginView = '/login';
  static const kRegisterRoleView = '/register-role';
  static const kCitizenSignupView = '/register/citizen';
  static const kStaffSignupView = '/register/staff';
  static const kCompanyApplicationView = '/register/company';

  static const kCitizenProfileView = '/citizen/profile';
  static const kPendingCompanyView = '/onboarding/pending-company';
  static const kPendingStaffView = '/onboarding/pending-staff';
  static const kLoginPendingView = kLoginView;

  static final GoRouter router = GoRouter(
    initialLocation: kSplashView,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => kSplashView),
      GoRoute(
        path: kSplashView,
        builder: (context, state) =>
            SplashView(onFinished: () => context.go(kOnboardingView)),
      ),
      GoRoute(
        path: kOnboardingView,
        builder: (context, state) =>
            OnboardingView(onComplete: () => context.go(kLoginView)),
      ),
      GoRoute(path: kLoginView, builder: (context, state) => const LoginView()),
      GoRoute(
        path: kRegisterRoleView,
        builder: (context, state) => const AuthRoleSelectionView(),
      ),
      GoRoute(
        path: kCitizenSignupView,
        builder: (context, state) => const CitizenSignupView(),
      ),
      GoRoute(
        path: kStaffSignupView,
        builder: (context, state) => const StaffSignupView(),
      ),
      GoRoute(
        path: kCompanyApplicationView,
        builder: (context, state) => const CompanyApplicationView(),
      ),
      GoRoute(
        path: kPendingCompanyView,
        builder: (context, state) {
          final extra = state.extra;
          return PendingCompanyView(
            initialData: extra is PendingCompanyDisplayData
                ? extra
                : const PendingCompanyDisplayData(
                    companyName: 'Your Waste Services Co.',
                    regionName: 'Assigned Coverage Region',
                    submittedAt: 'Submitted just now',
                  ),
          );
        },
      ),
      GoRoute(
        path: kPendingStaffView,
        builder: (context, state) => const PendingStaffView(),
      ),
      GoRoute(
        path: kCitizenProfileView,
        builder: (context, state) {
          final extra = state.extra;
          return CitizenProfileView(
            user: extra is ProfileDisplayData
                ? extra
                : const ProfileDisplayData(
                    fullName: 'Mariam Hassan',
                    email: 'mariam.hassan@example.com',
                    role: 'CITIZEN',
                    accountStatus: 'ACTIVE',
                    authProvider: 'GOOGLE',
                    phone: '+20 100 000 0000',
                  ),
          );
        },
      ),
      GoRoute(
        path: '/citizen/home',
        builder: (context, state) => CitizenHomeView(
          repository: CitizenHomeRepository(
            const CitizenHomeMockDataSource(),
            context.read<CitizenReportsRepository>(),
          ),
        ),
      ),
      GoRoute(
        path: '/citizen/report/new',
        builder: (context, state) =>
            NewReportView(repository: context.read<CitizenReportsRepository>()),
      ),
      GoRoute(
        path: '/citizen/reports',
        builder: (context, state) => CitizenReportsView(
          repository: context.read<CitizenReportsRepository>(),
        ),
      ),
      GoRoute(
        path: '/citizen/reports/:id/edit',
        builder: (context, state) => NewReportView(
          repository: context.read<CitizenReportsRepository>(),
          reportId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/citizen/reports/:id',
        builder: (context, state) =>
            ReportDetailsView(reportId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/citizen/tickets',
        builder: (context, state) => CitizenTicketsView(
          ticketsRepository: context.read<CitizenTicketsRepository>(),
          reportsRepository: context.read<CitizenReportsRepository>(),
        ),
      ),
    ],
  );
}
