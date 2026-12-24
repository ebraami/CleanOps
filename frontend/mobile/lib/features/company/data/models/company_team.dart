import 'company_area.dart';
import 'company_staff.dart';

enum CompanyTeamStatus {
  inactive('INACTIVE'),
  active('ACTIVE');

  const CompanyTeamStatus(this.value);

  final String value;
}

class CompanyTeam {
  const CompanyTeam({
    required this.id,
    required this.name,
    required this.status,
    required this.maxMembers,
    required this.activeMembersCount,
    required this.pendingMembersCount,
    this.operationsManager,
    this.area,
  });

  final String id;
  final String name;
  final CompanyTeamStatus status;

  final int maxMembers;
  final int activeMembersCount;
  final int pendingMembersCount;

  final CompanyStaff? operationsManager;
  final CompanyArea? area;

  int get occupiedMembersCount => activeMembersCount + pendingMembersCount;

  int get availableSlots => maxMembers - occupiedMembersCount;

  bool get canBeActivated =>
      area != null &&
      operationsManager?.status == CompanyStaffStatus.active &&
      activeMembersCount > 0;

  bool get isActive => status == CompanyTeamStatus.active;
}
