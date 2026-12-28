import 'package:equatable/equatable.dart';

import '../../data/models/company_staff.dart';
import '../../data/models/company_team.dart';

enum CompanyStaffViewStatus { initial, loading, success, failure }

class CompanyStaffState extends Equatable {
  const CompanyStaffState({
    this.status = CompanyStaffViewStatus.initial,
    this.staff = const [],
    this.teams = const [],
    this.selectedTeamId,
    this.isProcessing = false,
    this.processingStaffId,
    this.errorCode,
    this.errorMessage,
    this.successMessage,
  });

  final CompanyStaffViewStatus status;
  final List<CompanyStaff> staff;
  final List<CompanyTeam> teams;

  final String? selectedTeamId;

  final bool isProcessing;
  final String? processingStaffId;

  final String? errorCode;
  final String? errorMessage;
  final String? successMessage;

  // Staff filters

  List<CompanyStaff> get pendingStaff => staff
      .where((member) => member.status == CompanyStaffStatus.pendingApproval)
      .toList();

  List<CompanyStaff> get operationsManagers => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.operationsManager &&
            (member.status == CompanyStaffStatus.active ||
                member.status == CompanyStaffStatus.suspended),
      )
      .toList();

  List<CompanyStaff> get teamMembers => staff
      .where(
        (member) =>
            member.role == CompanyStaffRole.teamMember &&
            (member.status == CompanyStaffStatus.active ||
                member.status == CompanyStaffStatus.suspended),
      )
      .toList();

  List<CompanyStaff> get rejectedStaff => staff
      .where((member) => member.status == CompanyStaffStatus.rejected)
      .toList();

  /// All company teams (active and inactive setup teams) available for
  /// onboarding/assignment, matching backend CompanyStaffController.
  List<CompanyTeam> get assignableTeams => List<CompanyTeam>.unmodifiable(teams);

  List<CompanyTeam> get activeTeams =>
      teams.where((team) => team.isActive).toList();

  int get pendingCount => pendingStaff.length;

  int get operationsManagersCount => operationsManagers.length;

  int get teamMembersCount => teamMembers.length;

  int get rejectedCount => rejectedStaff.length;

  bool get hasPendingStaff => pendingStaff.isNotEmpty;

  bool get hasStaff => staff.isNotEmpty;

  bool get hasCapacityError => errorCode == 'CAPACITY_EXCEEDED';

  bool get hasStateConflict => errorCode == 'STATE_CONFLICT';

  CompanyStaffState copyWith({
    CompanyStaffViewStatus? status,
    List<CompanyStaff>? staff,
    List<CompanyTeam>? teams,
    String? selectedTeamId,
    bool clearSelectedTeam = false,
    bool? isProcessing,
    String? processingStaffId,
    bool clearProcessingStaffId = false,
    String? errorCode,
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
    bool clearSuccessMessage = false,
  }) {
    return CompanyStaffState(
      status: status ?? this.status,
      staff: staff ?? this.staff,
      teams: teams ?? this.teams,
      selectedTeamId: clearSelectedTeam
          ? null
          : (selectedTeamId ?? this.selectedTeamId),
      isProcessing: isProcessing ?? this.isProcessing,
      processingStaffId: clearProcessingStaffId
          ? null
          : (processingStaffId ?? this.processingStaffId),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearSuccessMessage
          ? null
          : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    staff,
    teams,
    selectedTeamId,
    isProcessing,
    processingStaffId,
    errorCode,
    errorMessage,
    successMessage,
  ];
}
