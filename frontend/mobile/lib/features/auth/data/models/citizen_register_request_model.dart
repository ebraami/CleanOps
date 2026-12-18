class CitizenRegisterRequestModel {
  final String fullName;
  final String email;
  final String password;
  final String? phone;

  const CitizenRegisterRequestModel({
    required this.fullName,
    required this.email,
    required this.password,
    this.phone,
  });

  Map<String, dynamic> toJson() {
    return {
      'fullName': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone!.isNotEmpty) 'phone': phone,
    };
  }
}