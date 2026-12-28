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
      if (phone != null && phone!.trim().isNotEmpty) 'phone': phone!.trim(),
      'companyName': companyName,
      'regionName': regionName,
      if (headquartersAddress.trim().isNotEmpty)
        'headquartersAddress': headquartersAddress.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      if (registrationNo.trim().isNotEmpty)
        'registrationNo': registrationNo.trim(),
      'contactEmail': contactEmail,
      if (contactPhone != null && contactPhone!.trim().isNotEmpty)
        'contactPhone': contactPhone!.trim(),
      'maxOpsManagers': maxOpsManagers,
      'maxTeamMembers': maxTeamMembers,
    };
  }
}
