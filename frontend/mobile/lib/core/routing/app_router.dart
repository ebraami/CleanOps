import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/storage/token_storage.dart';

import 'package:clean_ops/features/auth/domain/repositories/withdraw_company_application_repository.dart';

import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';

import 'package:clean_ops/features/auth/presentation/view/citizen_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/login_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_staff_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';

import 'package:clean_ops/features/auth/company_application/presentation/view/company_application_view.dart';

import 'package:clean_ops/features/onboarding/presentation/view/onboarding_view.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/features/splash/presentation/view/splash_view.dart';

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
        builder: (context, state) {
          return BlocProvider(
            create: (_) => getIt<StaffAuthCubit>(),
            child: const StaffSignupView(),
          );
        },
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
            onWithdraw: () async {
              try {
                await getIt<WithdrawCompanyApplicationRepository>()
                    .withdrawApplication();

                await getIt<TokenStorage>().deleteAccessToken();

                return null;
              } catch (error) {
                return 'Could not withdraw application. Please try again.';
              }
            },
            onLogout: () async {
              await getIt<TokenStorage>().deleteAccessToken();

              if (context.mounted) {
                context.go(kLoginView);
              }
            },
          );
        },
      ),
      GoRoute(
        path: kPendingStaffView,
        builder: (context, state) => PendingStaffView(
          onLogout: () async {
            await getIt<TokenStorage>().deleteAccessToken();

            if (context.mounted) {
              context.go(kLoginView);
            }
          },
        ),
      ),
      GoRoute(
        path: kCitizenProfileView,
        builder: (context, state) {
          final extra = state.extra;

          return CitizenProfileView(
            user: extra is ProfileDisplayData
                ? extra
                : const ProfileDisplayData(
                    fullName: '',
                    email: '',
                    role: 'CITIZEN',
                    accountStatus: '—',
                    authProvider: '—',
                  ),
            onLogout: () => context.go(kLoginView),
          );
        },
      ),
    ],
  );
}
