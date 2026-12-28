import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';

enum AuthDestinationKind {
  citizenProfile,
  pendingCompany,
  pendingStaff,
  activeStaffProfile,
  webOnlyRole,
  inactiveAccount,
}

class AuthDestination {
  final AuthDestinationKind kind;
  final String? route;
  final Object? extra;
  final String? blockedTitle;
  final String? blockedMessage;

  const AuthDestination({
    required this.kind,
    this.route,
    this.extra,
    this.blockedTitle,
    this.blockedMessage,
  });

  bool get isAllowed => route != null;
}

/// Resolves the destination screen for an authenticated CleanOps user.
class AuthSessionNavigator {
  const AuthSessionNavigator._();

  static const Set<String> _staffRoles = {'OPERATIONS_MANAGER', 'TEAM_MEMBER'};

  static const Set<String> _mobileActiveRoles = {
    'CITIZEN',
    'COMPANY_MANAGER',
    'OPERATIONS_MANAGER',
    'TEAM_MEMBER',
  };

  static ProfileDisplayData toProfileDisplayData(CitizenUserModel user) {
    return ProfileDisplayData(
      fullName: user.fullName,
      email: user.email,
      phone: user.phone,
      role: user.role,
      accountStatus: user.accountStatus,
      authProvider: user.authProvider,
      companyName: user.companyName,
      teamName: user.teamName,
    );
  }

  static AuthDestination resolve(CitizenUserModel user) {
    if (user.role == 'PLATFORM_ADMIN') {
      return const AuthDestination(
        kind: AuthDestinationKind.webOnlyRole,
        blockedTitle: 'Web Portal Required',
        blockedMessage:
            'Platform Administrator accounts are managed in the CleanOps web portal.',
      );
    }

    if (user.role == 'COMPANY_MANAGER' &&
        user.accountStatus == 'PENDING_APPROVAL') {
      return const AuthDestination(
        kind: AuthDestinationKind.pendingCompany,
        route: AppRouter.kPendingCompanyView,
      );
    }

    if (_staffRoles.contains(user.role) &&
        user.accountStatus == 'PENDING_APPROVAL') {
      return const AuthDestination(
        kind: AuthDestinationKind.pendingStaff,
        route: AppRouter.kPendingStaffView,
      );
    }

    if (user.accountStatus == 'ACTIVE' &&
        _mobileActiveRoles.contains(user.role)) {
      return switch (user.role) {
        'CITIZEN' => AuthDestination(
          kind: AuthDestinationKind.citizenProfile,
          route: AppRouter.kCitizenHomeView,
          extra: toProfileDisplayData(user),
        ),
        'COMPANY_MANAGER' => AuthDestination(
          kind: AuthDestinationKind.activeStaffProfile,
          route: AppRouter.kCompanyDashboardView,
          extra: toProfileDisplayData(user),
        ),
        'OPERATIONS_MANAGER' => AuthDestination(
          kind: AuthDestinationKind.activeStaffProfile,
          route: AppRouter.kOpsDashboardView,
          extra: user,
        ),
        _ => AuthDestination(
          kind: AuthDestinationKind.activeStaffProfile,
          route: AppRouter.kCrewTasksView,
          extra: user,
        ),
      };
    }

    return AuthDestination(
      kind: AuthDestinationKind.inactiveAccount,
      blockedTitle: 'Account Unavailable',
      blockedMessage:
          'Your account status (${user.accountStatus}) cannot access the app right now.',
    );
  }
}
