import 'package:clean_ops/features/company/data/models/company_staff.dart';
import 'package:clean_ops/features/company/data/models/company_team.dart';

enum CompanyTeamsStatus { initial, loading, success, failure }

class CompanyTeamsState {
  const CompanyTeamsState({
    this.status = CompanyTeamsStatus.initial,
    this.teams = const [],
    this.staff = const [],
    this.maxCompanyTeamMembers,
    this.selectedTeamId,
    this.isSaving = false,
    this.isActivating = false,
    this.processingTeamId,
    this.errorCode,
    this.errorMessage,
    this.successMessage,
  });

  final CompanyTeamsStatus status;
  final List<CompanyTeam> teams;
  final List<CompanyStaff> staff;
  final int? maxCompanyTeamMembers;
  final String? selectedTeamId;

  final bool isSaving;
  final bool isActivating;
  final String? processingTeamId;

  final String? errorCode;
  final String? errorMessage;
  final String? successMessage;

  bool get isLoading => status == CompanyTeamsStatus.loading;

  bool get hasTeams => teams.isNotEmpty;

  bool get hasActiveTeams =>
      teams.any((team) => team.status == CompanyTeamStatus.active);

  List<CompanyTeam> get activeTeams =>
      teams.where((team) => team.status == CompanyTeamStatus.active).toList();

  List<CompanyTeam> get inactiveTeams =>
      teams.where((team) => team.status == CompanyTeamStatus.inactive).toList();

  List<CompanyStaff> get availableOperationsManagers {
    final assignedOmIds = teams
        .map((team) => team.operationsManager?.id)
        .whereType<String>()
        .toSet();
    return staff.where((member) {
      return member.role == CompanyStaffRole.operationsManager &&
          member.status == CompanyStaffStatus.active &&
          member.teamId == null &&
          !assignedOmIds.contains(member.id);
    }).toList();
  }

  CompanyTeam? get selectedTeam {
    if (selectedTeamId == null) return null;

    for (final team in teams) {
      if (team.id == selectedTeamId) return team;
    }

    return null;
  }

  bool get hasCapacityError => errorCode == 'CAPACITY_EXCEEDED';

  bool get hasStateConflict => errorCode == 'STATE_CONFLICT';

  CompanyTeamsState copyWith({
    CompanyTeamsStatus? status,
    List<CompanyTeam>? teams,
    List<CompanyStaff>? staff,
    int? maxCompanyTeamMembers,
    String? selectedTeamId,
    bool clearSelectedTeam = false,
    bool? isSaving,
    bool? isActivating,
    String? processingTeamId,
    bool clearProcessingTeamId = false,
    String? errorCode,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccessMessage = false,
  }) {
    return CompanyTeamsState(
      status: status ?? this.status,
      teams: teams ?? this.teams,
      staff: staff ?? this.staff,
      maxCompanyTeamMembers:
          maxCompanyTeamMembers ?? this.maxCompanyTeamMembers,
      selectedTeamId: clearSelectedTeam
          ? null
          : selectedTeamId ?? this.selectedTeamId,
      isSaving: isSaving ?? this.isSaving,
      isActivating: isActivating ?? this.isActivating,
      processingTeamId: clearProcessingTeamId
          ? null
          : processingTeamId ?? this.processingTeamId,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      successMessage: clearSuccessMessage
          ? null
          : successMessage ?? this.successMessage,
    );
  }
}
