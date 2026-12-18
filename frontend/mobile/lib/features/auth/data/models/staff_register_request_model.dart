class StaffRegisterRequestModel {
  final String inviteCode;
  final String targetRole;
  final String fullName;
  final String email;
  final String password;
  final String? phone;

  const StaffRegisterRequestModel({
    required this.inviteCode,
    required this.targetRole,
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
  });

  Map<String, dynamic> toJson() {
    return {
      'inviteCode': inviteCode,
      'targetRole': targetRole,
      'fullName': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone!.isNotEmpty) 'phone': phone,
    };
  }
}
