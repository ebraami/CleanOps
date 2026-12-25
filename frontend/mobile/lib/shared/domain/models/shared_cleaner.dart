import 'package:equatable/equatable.dart';

const _unchangedTeamId = Object();
const _unchangedPhone = Object();
const _unchangedApprovedAt = Object();

/// Mirrors the backend `UserProfile` fields exposed by
/// `GET /companies/me/staff` for the Ops team screen.
class SharedCleaner extends Equatable {
  const SharedCleaner({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.accountStatus,
    required this.authProvider,
    required this.companyId,
    this.teamId,
    this.phone,
    this.approvedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String role;
  final String accountStatus;
  final String authProvider;
  final String companyId;
  final String? teamId;
  final String? phone;
  final DateTime? approvedAt;

  SharedCleaner copyWith({
    String? id,
    String? fullName,
    String? email,
    String? role,
    String? accountStatus,
    String? authProvider,
    String? companyId,
    Object? teamId = _unchangedTeamId,
    Object? phone = _unchangedPhone,
    Object? approvedAt = _unchangedApprovedAt,
  }) {
    return SharedCleaner(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      accountStatus: accountStatus ?? this.accountStatus,
      authProvider: authProvider ?? this.authProvider,
      companyId: companyId ?? this.companyId,
      teamId: identical(teamId, _unchangedTeamId)
          ? this.teamId
          : teamId as String?,
      phone: identical(phone, _unchangedPhone) ? this.phone : phone as String?,
      approvedAt: identical(approvedAt, _unchangedApprovedAt)
          ? this.approvedAt
          : approvedAt as DateTime?,
    );
  }

  @override
  List<Object?> get props => [
    id,
    fullName,
    email,
    role,
    accountStatus,
    authProvider,
    companyId,
    teamId,
    phone,
    approvedAt,
  ];
}
