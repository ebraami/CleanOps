import 'package:equatable/equatable.dart';

import '../../data/models/company_profile.dart';
import '../../data/models/company_report.dart';
import '../../data/models/company_staff.dart';
import '../../data/models/company_team.dart';
import '../../data/models/company_ticket.dart';

enum CompanyDashboardStatus { initial, loading, success, empty, failure }

class CompanyDashboardState extends Equatable {
  const CompanyDashboardState({
    this.status = CompanyDashboardStatus.initial,
    this.profile,
    this.teams = const [],
    this.staff = const [],
    this.reports = const [],
    this.escalatedTickets = const [],
    this.errorMessage,
  });

  final CompanyDashboardStatus status;
  final CompanyProfile? profile;
  final List<CompanyTeam> teams;
  final List<CompanyStaff> staff;
  final List<CompanyReport> reports;
  final List<CompanyTicket> escalatedTickets;
  final String? errorMessage;

  // Dashboard mode

  int get activeTeamsCount => teams.where((team) => team.isActive).length;

  int get totalTeamsCount => teams.length;

  bool get isSetupMode => profile != null && activeTeamsCount == 0;

  // Staff capacity: Operations Managers

  int get activeOperationsManagersCount => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.operationsManager &&
            member.status == CompanyStaffStatus.active,
      )
      .length;

  int get pendingOperationsManagersCount => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.operationsManager &&
            member.status == CompanyStaffStatus.pendingApproval,
      )
      .length;

  int get occupiedOperationsManagersCount =>
      activeOperationsManagersCount + pendingOperationsManagersCount;

  int get maxOperationsManagers => profile?.maxOpsManagers ?? 0;

  // Staff capacity: Team Members / Cleaners

  int get activeTeamMembersCount => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.teamMember &&
            member.status == CompanyStaffStatus.active,
      )
      .length;

  int get pendingTeamMembersCount => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.teamMember &&
            member.status == CompanyStaffStatus.pendingApproval,
      )
      .length;

  int get occupiedTeamMembersCount =>
      activeTeamMembersCount + pendingTeamMembersCount;

  int get maxTeamMembers => profile?.maxTeamMembers ?? 0;

  // Reports

  int get openBacklogCount =>
      reports.where((report) => !report.isResolved).length;

  int get resolvedReportsCount =>
      reports.where((report) => report.isResolved).length;

  int get totalReportsCount => reports.length;

  double get resolutionRate {
    if (reports.isEmpty) return 0;

    return resolvedReportsCount / reports.length;
  }

  int get escalatedTicketsCount => escalatedTickets.length;

  bool get hasData =>
      profile != null ||
      teams.isNotEmpty ||
      staff.isNotEmpty ||
      reports.isNotEmpty;

  CompanyDashboardState copyWith({
    CompanyDashboardStatus? status,
    CompanyProfile? profile,
    List<CompanyTeam>? teams,
    List<CompanyStaff>? staff,
    List<CompanyReport>? reports,
    List<CompanyTicket>? escalatedTickets,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CompanyDashboardState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      teams: teams ?? this.teams,
      staff: staff ?? this.staff,
      reports: reports ?? this.reports,
      escalatedTickets: escalatedTickets ?? this.escalatedTickets,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    profile,
    teams,
    staff,
    reports,
    escalatedTickets,
    errorMessage,
  ];
}
