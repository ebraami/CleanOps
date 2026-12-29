import 'package:clean_ops/features/company/presentation/cubit/company_teams_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_cubit.dart';
import 'package:clean_ops/features/company/presentation/views/company_teams_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/dio_consumer.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/app_preferences.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/presentation/view/account_status_view.dart';
import 'package:clean_ops/features/auth/presentation/view/not_found_view.dart';
import 'package:clean_ops/features/auth/presentation/view/offline_retry_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_tickets_view.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/withdraw_company_application_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/password_reset_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/check_email_view.dart';
import 'package:clean_ops/features/auth/presentation/view/citizen_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/forgot_password_view.dart';
import 'package:clean_ops/features/auth/presentation/view/login_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_staff_view.dart';
import 'package:clean_ops/features/auth/presentation/view/reset_password_success_view.dart';
import 'package:clean_ops/features/auth/presentation/view/reset_password_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/verify_reset_code_view.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/company_application_view.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/citizen_home_view.dart';
import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/new_report_view.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/citizen_reports_view.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/report_details_view.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/citizen_tickets_view.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';

// Company Manager
import 'package:clean_ops/features/company/presentation/cubit/company_dashboard_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_reports_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_cubit.dart';
import 'package:clean_ops/features/company/presentation/views/company_dashboard_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_profile_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_profile_edit_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_reports_view.dart';
import 'package:clean_ops/features/company/presentation/views/company_staff_view.dart';

import 'package:clean_ops/features/onboarding/presentation/view/onboarding_view.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/ops_dashboard_view.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/ops_assignments_view.dart';
import 'package:clean_ops/features/ops/team/presentation/view/ops_team_view.dart';
import 'package:clean_ops/features/ops/shared/presentation/view/ops_navigation_shell.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_route_view.dart';
import 'package:clean_ops/features/splash/presentation/view/splash_view.dart';
import 'package:clean_ops/features/crew/shared/presentation/view/crew_navigation_shell.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/crew_task_queue_view.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/crew_task_detail_view.dart';
import 'package:clean_ops/features/crew/tickets/presentation/view/crew_tickets_view.dart';

abstract class AppRouter {
  static const kSplashView = '/splash';
  static const kOnboardingView = '/onboarding';
  static const kLoginView = '/login';
  static const kForgotPasswordView = '/auth/forgot-password';
  static const kCheckEmailView = '/auth/forgot-password/check-email';
  static const kVerifyResetCodeView = '/auth/reset-password/verify-code';
  static const kResetPasswordView = '/auth/reset-password';
  static const kResetPasswordSuccessView = '/auth/reset-password/success';
  static const kRegisterRoleView = '/register-role';
  static const kCitizenSignupView = '/register/citizen';
  static const kStaffSignupView = '/register/staff';
  static const kCompanyApplicationView = '/register/company';

  static const kCitizenHomeView = '/citizen/home';
  static const kCitizenProfileView = '/citizen/profile';

  static const kCompanyDashboardView = '/company/dashboard';
  static const kCompanyProfileView = '/company/profile';
  static const kCompanyProfileEditView = '/company/profile/edit';
  static const kCompanyStaffView = '/company/staff';
  static const kCompanyTeamsView = '/company/teams-areas';
  static const kCompanyReportsView = '/company/reports';
  static const kCompanyTicketsView = '/company/tickets';

  static const kOpsDashboardView = '/ops/dashboard';
  static const kCrewTasksView = '/crew/tasks';
  static const kPendingCompanyView = '/onboarding/pending-company';
  static const kPendingStaffView = '/onboarding/pending-staff';
  static const kAccountStatusView = '/account-status';
  static const kOfflineView = '/offline';
  static const kLoginPendingView = kLoginView;

  static final GlobalKey<NavigatorState> _rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'cleanops_root_nav');
  static const AppPreferences _prefs = AppPreferences();
  static CitizenUserModel? _activeSessionUser;
  static bool? _cachedHasToken;
  static bool _sessionExpiredDialogOpen = false;

  static void setActiveSessionUser(CitizenUserModel? user) {
    _activeSessionUser = user;
    if (user != null) {
      _cachedHasToken = true;
    }
  }

  /// Updates the cached token flag used for synchronous route-guard checks.
  static void setCachedHasToken(bool? hasToken) {
    _cachedHasToken = hasToken;
  }

  static bool _isProtectedPath(String path) =>
      path.startsWith('/citizen/') ||
      path.startsWith('/company/') ||
      path.startsWith('/ops/') ||
      path.startsWith('/crew/') ||
      path == kPendingCompanyView ||
      path == kPendingStaffView;

  static String? _homeForRole(String role) => switch (role) {
    'CITIZEN' => kCitizenHomeView,
    'COMPANY_MANAGER' => kCompanyDashboardView,
    'OPERATIONS_MANAGER' => kOpsDashboardView,
    'TEAM_MEMBER' => kCrewTasksView,
    _ => null,
  };

  static String? _resolveUserRoute({
    required String role,
    required String accountStatus,
    required String? fallbackRoute,
  }) {
    if (accountStatus == 'ACTIVE') {
      return switch (role) {
        'COMPANY_MANAGER' => kCompanyDashboardView,
        'OPERATIONS_MANAGER' => kOpsDashboardView,
        'TEAM_MEMBER' => kCrewTasksView,
        _ => fallbackRoute,
      };
    }

    return fallbackRoute;
  }

  static final GoRouter router = _createRouter();

  static GoRouter _createRouter() {
    final goRouter = GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: kSplashView,
      errorBuilder: (context, state) => NotFoundView(path: state.uri.path),
      redirect: (context, state) {
        final path = state.uri.path;
        if (!_isProtectedPath(path)) return null;

        final user = _activeSessionUser;
        if (user == null) {
          if (_cachedHasToken == true) return null;
          if (_cachedHasToken == false) return kLoginView;
          if (getIt.isRegistered<TokenStorage>()) {
            // Check token asynchronously only on cold start before Splash resolves.
            return _redirectIfMissingToken(path);
          }
          return kLoginView;
        }

        if (user.accountStatus == 'PENDING_APPROVAL') {
          final allowed = user.role == 'COMPANY_MANAGER'
              ? kPendingCompanyView
              : kPendingStaffView;
          return path == allowed ? null : allowed;
        }

        if (user.accountStatus == 'ACTIVE') {
          final allowedPrefix = switch (user.role) {
            'CITIZEN' => '/citizen/',
            'COMPANY_MANAGER' => '/company/',
            'OPERATIONS_MANAGER' => '/ops/',
            'TEAM_MEMBER' => '/crew/',
            _ => null,
          };
          if (allowedPrefix != null && !path.startsWith(allowedPrefix)) {
            return _homeForRole(user.role);
          }
        }
        return null;
      },
      routes: [
        GoRoute(path: '/', redirect: (context, state) => kSplashView),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => OpsNavigationShell(shell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/ops/dashboard',
                  builder: (context, state) => OpsDashboardView(
                    repository: getIt<SharedAssignmentRepository>(),
                    operationsManagerId: state.extra is CitizenUserModel
                        ? (state.extra as CitizenUserModel).id
                        : null,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/ops/assignments',
                  builder: (context, state) => OpsAssignmentsView(
                    repository: getIt<SharedAssignmentRepository>(),
                    operationsManagerId: state.extra is CitizenUserModel
                        ? (state.extra as CitizenUserModel).id
                        : null,
                    initialFilter:
                        state.uri.queryParameters['filter'] == 'PENDING_REVIEW'
                        ? AssignmentStatus.pendingReview
                        : null,
                    navigationRequest: state.extra is Map<String, String>
                        ? state.extra as Map<String, String>
                        : null,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/ops/team',
                  builder: (context, state) => OpsTeamView(
                    repository: getIt<SharedAssignmentRepository>(),
                    operationsManagerId: state.extra is CitizenUserModel
                        ? (state.extra as CitizenUserModel).id
                        : null,
                  ),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/ops/profile',
                  builder: (context, state) {
                    final extra = state.extra;
                    return CitizenProfileRouteView(
                      initialUser: extra is ProfileDisplayData
                          ? extra
                          : ProfileDisplayData(
                              fullName: _activeSessionUser?.fullName ?? '',
                              email: _activeSessionUser?.email ?? '',
                              phone: _activeSessionUser?.phone,
                              role: 'OPERATIONS_MANAGER',
                              accountStatus:
                                  _activeSessionUser?.accountStatus ?? 'ACTIVE',
                              authProvider:
                                  _activeSessionUser?.authProvider ?? 'LOCAL',
                              companyName: _activeSessionUser?.companyName,
                              teamName: _activeSessionUser?.teamName,
                            ),
                      userRepository: getIt<UserRepository>(),
                      tokenStorage: getIt<TokenStorage>(),
                      googleIdentityService: getIt<GoogleIdentityService>(),
                      onSignedOut: () {
                        _clearCitizenCaches();
                        context.go(kLoginView);
                      },
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: kSplashView,
          builder: (context, state) => SplashView(
            onResolveSession: () async {
              final token = await getIt<TokenStorage>().getAccessToken();
              if (!context.mounted) return;

              if (token == null || token.trim().isEmpty) {
                final seen = await _prefs.hasCompletedOnboarding();
                if (!context.mounted) return;
                context.go(seen ? kLoginView : kOnboardingView);
                return;
              }

              try {
                final user = await getIt<UserRepository>().getMe();
                if (!context.mounted) return;

                final destination = AuthSessionNavigator.resolve(user);
                final route = _resolveUserRoute(
                  role: user.role,
                  accountStatus: user.accountStatus,
                  fallbackRoute: destination.route,
                );

                if (destination.isAllowed && route != null) {
                  _activeSessionUser = user;
                  context.go(route, extra: destination.extra);
                  return;
                }

                await _clearSession();

                if (context.mounted) {
                  context.go(
                    kAccountStatusView,
                    extra: AccountStatusArgs(
                      status: user.role == 'PLATFORM_ADMIN'
                          ? 'WEB_ONLY'
                          : user.accountStatus,
                      title: destination.blockedTitle,
                      message: destination.blockedMessage,
                    ),
                  );
                }
              } on DioException catch (error) {
                final code = error.response?.statusCode;

                if (code == 401 || code == 403 || code == 404) {
                  await _clearSession();
                  if (context.mounted) {
                    context.go(
                      kLoginView,
                      extra: code == 401 ? LoginNotice.sessionExpired : null,
                    );
                  }
                  return;
                }

                if (context.mounted) {
                  context.go(kOfflineView);
                }
              } catch (_) {
                if (context.mounted) {
                  context.go(kOfflineView);
                }
              }
            },
          ),
        ),
        GoRoute(
          path: kAccountStatusView,
          builder: (context, state) {
            final args = state.extra is AccountStatusArgs
                ? state.extra as AccountStatusArgs
                : const AccountStatusArgs(status: 'UNAVAILABLE');
            return AccountStatusView(args: args);
          },
        ),
        GoRoute(
          path: kOfflineView,
          builder: (context, state) => const OfflineRetryView(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => CrewNavigationShell(shell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: kCrewTasksView,
                  builder: (context, state) => CrewTaskQueueView(
                    repository: getIt<SharedAssignmentRepository>(),
                    user: state.extra is CitizenUserModel
                        ? state.extra as CitizenUserModel
                        : _activeSessionUser,
                  ),
                  routes: [
                    GoRoute(
                      path: ':id',
                      builder: (context, state) {
                        final user = state.extra is CitizenUserModel
                            ? state.extra as CitizenUserModel
                            : _activeSessionUser;
                        return CrewTaskDetailView(
                          repository: getIt<SharedAssignmentRepository>(),
                          photoPickerService: getIt<PhotoPickerService>(),
                          user: user,
                          assignmentId: state.pathParameters['id']!,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/crew/tickets',
                  builder: (context, state) => const CrewTicketsView(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/crew/profile',
                  builder: (context, state) {
                    final extra = state.extra;
                    return CitizenProfileRouteView(
                      initialUser: extra is ProfileDisplayData
                          ? extra
                          : ProfileDisplayData(
                              fullName: _activeSessionUser?.fullName ?? '',
                              email: _activeSessionUser?.email ?? '',
                              phone: _activeSessionUser?.phone,
                              role: 'TEAM_MEMBER',
                              accountStatus:
                                  _activeSessionUser?.accountStatus ?? 'ACTIVE',
                              authProvider:
                                  _activeSessionUser?.authProvider ?? 'LOCAL',
                              companyName: _activeSessionUser?.companyName,
                              teamName: _activeSessionUser?.teamName,
                            ),
                      userRepository: getIt<UserRepository>(),
                      tokenStorage: getIt<TokenStorage>(),
                      googleIdentityService: getIt<GoogleIdentityService>(),
                      onSignedOut: () {
                        _clearCitizenCaches();
                        context.go(kLoginView);
                      },
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: kOnboardingView,
          builder: (context, state) => OnboardingView(
            onComplete: () async {
              await _prefs.setOnboardingCompleted();
              if (context.mounted) {
                context.go(kLoginView);
              }
            },
          ),
        ),
        GoRoute(
          path: kLoginView,
          builder: (context, state) => LoginView(
            notice: state.extra is LoginNotice
                ? state.extra as LoginNotice
                : null,
          ),
        ),
        ShellRoute(
          builder: (context, state, child) {
            final initialEmail = state.extra is String
                ? state.extra as String
                : (state.extra is PasswordResetArgs
                      ? (state.extra as PasswordResetArgs).email
                      : '');
            final initialToken = state.extra is PasswordResetArgs
                ? (state.extra as PasswordResetArgs).resetToken
                : null;
            final initialInfo = state.extra is PasswordResetArgs
                ? (state.extra as PasswordResetArgs).serverMessage
                : null;
            return BlocProvider(
              create: (_) => PasswordResetCubit(
                repository: getIt<PasswordResetRepository>(),
                initialEmail: initialEmail,
                initialResetToken: initialToken,
                initialInfoMessage: initialInfo,
              ),
              child: child,
            );
          },
          routes: [
            GoRoute(
              path: kForgotPasswordView,
              builder: (context, state) {
                final initialEmail = state.extra is String
                    ? state.extra as String
                    : (state.extra is PasswordResetArgs
                          ? (state.extra as PasswordResetArgs).email
                          : '');
                return ForgotPasswordView(initialEmail: initialEmail);
              },
            ),
            GoRoute(
              path: kCheckEmailView,
              builder: (context, state) {
                final args = state.extra is PasswordResetArgs
                    ? state.extra as PasswordResetArgs
                    : const PasswordResetArgs();
                return CheckEmailView(args: args);
              },
            ),
            GoRoute(
              path: kVerifyResetCodeView,
              builder: (context, state) {
                final args = state.extra is PasswordResetArgs
                    ? state.extra as PasswordResetArgs
                    : const PasswordResetArgs();
                return VerifyResetCodeView(args: args);
              },
            ),
            GoRoute(
              path: kResetPasswordView,
              builder: (context, state) {
                final args = state.extra is PasswordResetArgs
                    ? state.extra as PasswordResetArgs
                    : const PasswordResetArgs();
                return ResetPasswordView(args: args);
              },
            ),
          ],
        ),
        GoRoute(
          path: kResetPasswordSuccessView,
          builder: (context, state) => const ResetPasswordSuccessView(),
        ),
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

        // Company Manager Dashboard
        GoRoute(
          path: kCompanyDashboardView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyDashboardCubit>()..loadDashboard(),
              child: const CompanyDashboardView(),
            );
          },
        ),

        // Company Manager Profile
        GoRoute(
          path: kCompanyProfileView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyProfileCubit>()..loadProfile(),
              child: const CompanyProfileView(),
            );
          },
        ),

        // Company Manager Personal Account (Screen 20)
        GoRoute(
          path: '/company/account',
          builder: (context, state) {
            final extra = state.extra;
            return CitizenProfileRouteView(
              initialUser: extra is ProfileDisplayData
                  ? extra
                  : ProfileDisplayData(
                      fullName: _activeSessionUser?.fullName ?? '',
                      email: _activeSessionUser?.email ?? '',
                      phone: _activeSessionUser?.phone,
                      role: 'COMPANY_MANAGER',
                      accountStatus: _activeSessionUser?.accountStatus ?? 'ACTIVE',
                      authProvider: _activeSessionUser?.authProvider ?? 'LOCAL',
                      companyName: _activeSessionUser?.companyName,
                      teamName: _activeSessionUser?.teamName,
                    ),
              userRepository: getIt<UserRepository>(),
              tokenStorage: getIt<TokenStorage>(),
              googleIdentityService: getIt<GoogleIdentityService>(),
              onSignedOut: () {
                _clearCitizenCaches();
                context.go(kLoginView);
              },
            );
          },
        ),

        // Company Manager Edit Profile
        GoRoute(
          path: kCompanyProfileEditView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyProfileCubit>()..loadProfile(),
              child: const CompanyProfileEditView(),
            );
          },
        ),

        // Company Manager Staff
        GoRoute(
          path: kCompanyStaffView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyStaffCubit>()..loadStaff(),
              child: const CompanyStaffView(),
            );
          },
        ),
        // Company Manager Teams & Areas
        GoRoute(
          path: kCompanyTeamsView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyTeamsCubit>()..loadTeams(),
              child: const CompanyTeamsView(),
            );
          },
        ),

        // Company Manager Reports (read-only)
        GoRoute(
          path: kCompanyReportsView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyReportsCubit>()..loadReports(),
              child: const CompanyReportsView(),
            );
          },
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) {
                return BlocProvider(
                  create: (_) =>
                      getIt<CompanyReportsCubit>()
                        ..loadReportById(state.pathParameters['id']!),
                  child: CompanyReportDetailView(
                    reportId: state.pathParameters['id']!,
                  ),
                );
              },
            ),
          ],
        ),

        // Company Manager Tickets
        GoRoute(
          path: kCompanyTicketsView,
          builder: (context, state) {
            return BlocProvider(
              create: (_) => getIt<CompanyTicketsCubit>()..loadTickets(),
              child: const CompanyTicketsView(),
            );
          },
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
              fetchOnInit: true,
              onRefreshStatus: () async {
                final details = await getIt<CompanyApplicationRepository>()
                    .getMyApplication();

                if (details.status.toUpperCase() == 'APPROVED') {
                  final user = await getIt<UserRepository>().getMe();
                  if (!context.mounted) return null;

                  final destination = AuthSessionNavigator.resolve(user);
                  final route = _resolveUserRoute(
                    role: user.role,
                    accountStatus: user.accountStatus,
                    fallbackRoute: destination.route,
                  );

                  if (destination.isAllowed && route != null) {
                    _activeSessionUser = user;
                    context.go(route, extra: destination.extra);
                    return null;
                  }

                  await _clearSession();
                  if (context.mounted) {
                    context.go(
                      kAccountStatusView,
                      extra: AccountStatusArgs(
                        status: user.accountStatus,
                        title: destination.blockedTitle,
                        message: destination.blockedMessage,
                      ),
                    );
                  }
                  return null;
                }

                return PendingCompanyDisplayData(
                  companyName: details.companyName.isNotEmpty
                      ? details.companyName
                      : 'Your Waste Services Co.',
                  regionName: details.regionName.isNotEmpty
                      ? details.regionName
                      : 'Assigned Coverage Region',
                  submittedAt: _formatTimestamp(details.submittedAt),
                  status: details.status,
                  rejectionReason: details.rejectionReason,
                );
              },
              onWithdraw: () async {
                try {
                  await getIt<WithdrawCompanyApplicationRepository>()
                      .withdrawApplication();

                  await _clearSession();

                  return null;
                } catch (_) {
                  return 'Could not withdraw application. Please try again.';
                }
              },
              onLogout: () async {
                await _clearSession();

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
            onCheckStatus: () async {
              final user = await getIt<UserRepository>().getMe();
              if (!context.mounted) return true;

              if (user.accountStatus == 'PENDING_APPROVAL') {
                return false;
              }

              final destination = AuthSessionNavigator.resolve(user);
              final route = _resolveUserRoute(
                role: user.role,
                accountStatus: user.accountStatus,
                fallbackRoute: destination.route,
              );

              if (destination.isAllowed && route != null) {
                _activeSessionUser = user;
                context.go(route, extra: destination.extra);
                return true;
              }

              await _clearSession();

              if (context.mounted) {
                context.go(
                  kAccountStatusView,
                  extra: AccountStatusArgs(
                    status: user.accountStatus,
                    title: destination.blockedTitle,
                    message: destination.blockedMessage,
                  ),
                );
              }

              return true;
            },
            onLogout: () async {
              await _clearSession();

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

            return CitizenProfileRouteView(
              initialUser: extra is ProfileDisplayData
                  ? extra
                  : const ProfileDisplayData(
                      fullName: '',
                      email: '',
                      role: 'CITIZEN',
                      accountStatus: '—',
                      authProvider: '—',
                    ),
              userRepository: getIt<UserRepository>(),
              tokenStorage: getIt<TokenStorage>(),
              googleIdentityService: getIt<GoogleIdentityService>(),
              onSignedOut: () {
                _clearCitizenCaches();
                context.go(kLoginView);
              },
            );
          },
        ),
        GoRoute(
          path: kCitizenHomeView,
          builder: (context, state) {
            final reportsRepository = context.read<CitizenReportsRepository>();
            final useRemote = reportsRepository.hasRemote;

            return CitizenHomeView(
              repository: CitizenHomeRepository(
                const CitizenHomeMockDataSource(),
                reportsRepository,
                remoteDataSource:
                    useRemote && getIt.isRegistered<CitizenRemoteDataSource>()
                    ? getIt<CitizenRemoteDataSource>()
                    : null,
                userRepository:
                    useRemote && getIt.isRegistered<UserRepository>()
                    ? getIt<UserRepository>()
                    : null,
              ),
            );
          },
        ),
        GoRoute(
          path: '/citizen/report/new',
          builder: (context, state) {
            final reportsRepository = context.read<CitizenReportsRepository>();
            final useNative = reportsRepository.hasRemote;

            return NewReportView(
              repository: reportsRepository,
              locationService:
                  useNative && getIt.isRegistered<LocationService>()
                  ? getIt<LocationService>()
                  : null,
              photoPickerService:
                  useNative && getIt.isRegistered<PhotoPickerService>()
                  ? getIt<PhotoPickerService>()
                  : null,
            );
          },
        ),
        GoRoute(
          path: '/citizen/reports',
          builder: (context, state) => CitizenReportsView(
            repository: context.read<CitizenReportsRepository>(),
          ),
        ),
        GoRoute(
          path: '/citizen/reports/:id/edit',
          builder: (context, state) {
            final reportsRepository = context.read<CitizenReportsRepository>();
            final useNative = reportsRepository.hasRemote;

            return NewReportView(
              repository: reportsRepository,
              reportId: state.pathParameters['id']!,
              locationService:
                  useNative && getIt.isRegistered<LocationService>()
                  ? getIt<LocationService>()
                  : null,
              photoPickerService:
                  useNative && getIt.isRegistered<PhotoPickerService>()
                  ? getIt<PhotoPickerService>()
                  : null,
            );
          },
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

    if (getIt.isRegistered<ApiConsumer>()) {
      final consumer = getIt<ApiConsumer>();

      if (consumer is DioConsumer) {
        consumer.onUnauthorized = () async {
          await _clearSession();

          final path = goRouter.routerDelegate.currentConfiguration.uri.path;
          if (path == kSplashView ||
              path == kOnboardingView ||
              path == kLoginView) {
            return;
          }

          final navContext = _rootNavigatorKey.currentContext;
          if (navContext == null || !navContext.mounted) {
            goRouter.go(kLoginView, extra: LoginNotice.sessionExpired);
            return;
          }

          if (_sessionExpiredDialogOpen) return;
          _sessionExpiredDialogOpen = true;
          try {
            await showDialog<void>(
              context: navContext,
              barrierDismissible: false,
              builder: (dialogContext) => PopScope(
                canPop: false,
                child: AlertDialog(
                  title: const Text('Session Expired'),
                  content: const Text(
                    'Your session has expired. Please sign in again to continue.',
                  ),
                  actions: [
                    FilledButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        goRouter.go(
                          kLoginView,
                          extra: LoginNotice.sessionExpired,
                        );
                      },
                      child: const Text('Sign in again'),
                    ),
                  ],
                ),
              ),
            );
          } finally {
            _sessionExpiredDialogOpen = false;
          }
        };
      }
    }

    return goRouter;
  }

  static Future<String?> _redirectIfMissingToken(String path) async {
    try {
      final token = await getIt<TokenStorage>().getAccessToken();
      if (token == null || token.trim().isEmpty) {
        _cachedHasToken = false;
        return kLoginView;
      }
      _cachedHasToken = true;
    } catch (_) {
      _cachedHasToken = false;
      return kLoginView;
    }
    return null;
  }

  static void clearAllCaches() {
    _activeSessionUser = null;
    _cachedHasToken = false;
    if (getIt.isRegistered<CitizenReportsRepository>()) {
      getIt<CitizenReportsRepository>().clear(notify: false);
    }

    if (getIt.isRegistered<CitizenTicketsRepository>()) {
      getIt<CitizenTicketsRepository>().clear();
    }

    if (getIt.isRegistered<SharedAssignmentRepository>()) {
      getIt<SharedAssignmentRepository>().clearRemoteCache();
    }
  }

  static void _clearCitizenCaches() => clearAllCaches();

  static Future<void> _clearSession() async {
    clearAllCaches();
    await getIt<TokenStorage>().deleteAccessToken();
    await getIt<GoogleIdentityService>().signOut();
  }

  static String _formatTimestamp(String? iso) {
    if (iso == null || iso.trim().isEmpty) {
      return 'Submitted recently';
    }

    final parsed = DateTime.tryParse(iso)?.toLocal();

    if (parsed == null) {
      return iso;
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final month = months[parsed.month - 1];
    final hour = parsed.hour.toString().padLeft(2, '0');
    final minute = parsed.minute.toString().padLeft(2, '0');

    return '${parsed.day} $month ${parsed.year}, $hour:$minute';
  }
}
