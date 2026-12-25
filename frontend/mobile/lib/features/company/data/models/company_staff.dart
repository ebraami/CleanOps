// ignore: depend_on_referenced_packages
import 'package:characters/characters.dart';

enum CompanyStaffRole {
  operationsManager('OPERATIONS_MANAGER'),
  teamMember('TEAM_MEMBER');

  const CompanyStaffRole(this.value);

  final String value;
}

enum CompanyStaffStatus {
  pendingApproval('PENDING_APPROVAL'),
  active('ACTIVE'),
  suspended('SUSPENDED'),
  rejected('REJECTED');

  const CompanyStaffStatus(this.value);

  final String value;
}

class CompanyStaff {
  const CompanyStaff({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.status,
    this.phone,
    this.teamId,
    this.teamName,
    this.appliedAt,
    this.approvedAt,
    this.rejectedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;

  final CompanyStaffRole role;
  final CompanyStaffStatus status;

  final String? teamId;
  final String? teamName;

  final DateTime? appliedAt;
  final DateTime? approvedAt;
  final DateTime? rejectedAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));

    if (parts.isEmpty || parts.first.isEmpty) return '';

    if (parts.length == 1) {
      return parts.first.characters.first.toUpperCase();
    }

    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }

  bool get isPending => status == CompanyStaffStatus.pendingApproval;
}
