class CompanyApplicationRequestModel {
  final String fullName;
  final String email;
  final String password;
  final String? phone;

  final String companyName;
  final String regionName;
  final String headquartersAddress;
  final String description;
  final String registrationNo;
  final String contactEmail;
  final String? contactPhone;

  final int maxOpsManagers;
  final int maxTeamMembers;

  const CompanyApplicationRequestModel({
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
    required this.companyName,
    required this.regionName,
    required this.headquartersAddress,
    required this.description,
    required this.registrationNo,
    required this.contactEmail,
    this.contactPhone,
    required this.maxOpsManagers,
    required this.maxTeamMembers,
  });

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone!.isNotEmpty) 'phone': phone,
      'companyName': companyName,
      'regionName': regionName,
      'headquartersAddress': headquartersAddress,
      'description': description,
      'registrationNo': registrationNo,
      'contactEmail': contactEmail,
      if (contactPhone != null && contactPhone!.isNotEmpty)
        'contactPhone': contactPhone,
      'maxOpsManagers': maxOpsManagers,
      'maxTeamMembers': maxTeamMembers,
    };
  }
}
