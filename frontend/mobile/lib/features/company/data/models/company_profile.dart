enum CompanyStatus {
  active('ACTIVE'),
  inactive('INACTIVE');

  const CompanyStatus(this.label);

  final String label;
}

class CompanyProfile {
  const CompanyProfile({
    required this.id,
    required this.name,
    required this.regionName,
    required this.contactEmail,
    required this.maxOpsManagers,
    required this.maxTeamMembers,
    required this.occupiedOpsManagers,
    required this.occupiedTeamMembers,
    required this.activeTeamsCount,
    required this.status,
    required this.inviteCode,
    this.contactPhone,
    this.headquartersAddress,
    this.registrationNo,
    this.description,
  });

  final String id;
  final String name;
  final String regionName;
  final String contactEmail;
  final String? contactPhone;
  final String? headquartersAddress;
  final String? registrationNo;
  final String? description;

  final int maxOpsManagers;
  final int maxTeamMembers;
  final int occupiedOpsManagers;
  final int occupiedTeamMembers;
  final int activeTeamsCount;

  final CompanyStatus status;
  final String inviteCode;

  int get availableOpsManagerSlots => maxOpsManagers - occupiedOpsManagers;
  int get availableTeamMemberSlots => maxTeamMembers - occupiedTeamMembers;
  bool get isSetupRequired => activeTeamsCount == 0;

  CompanyProfile copyWith({
    String? name,
    String? regionName,
    String? contactEmail,
    String? contactPhone,
    String? headquartersAddress,
    String? registrationNo,
    String? description,
    int? maxOpsManagers,
    int? maxTeamMembers,
    int? occupiedOpsManagers,
    int? occupiedTeamMembers,
    int? activeTeamsCount,
    CompanyStatus? status,
    String? inviteCode,
    bool clearContactPhone = false,
    bool clearHeadquartersAddress = false,
    bool clearRegistrationNo = false,
    bool clearDescription = false,
  }) {
    return CompanyProfile(
      id: id,
      name: name ?? this.name,
      regionName: regionName ?? this.regionName,
      contactEmail: contactEmail ?? this.contactEmail,
      contactPhone: clearContactPhone
          ? null
          : contactPhone ?? this.contactPhone,
      headquartersAddress: clearHeadquartersAddress
          ? null
          : headquartersAddress ?? this.headquartersAddress,
      registrationNo: clearRegistrationNo
          ? null
          : registrationNo ?? this.registrationNo,
      description: clearDescription ? null : description ?? this.description,
      maxOpsManagers: maxOpsManagers ?? this.maxOpsManagers,
      maxTeamMembers: maxTeamMembers ?? this.maxTeamMembers,
      occupiedOpsManagers: occupiedOpsManagers ?? this.occupiedOpsManagers,
      occupiedTeamMembers: occupiedTeamMembers ?? this.occupiedTeamMembers,
      activeTeamsCount: activeTeamsCount ?? this.activeTeamsCount,
      status: status ?? this.status,
      inviteCode: inviteCode ?? this.inviteCode,
    );
  }
}
