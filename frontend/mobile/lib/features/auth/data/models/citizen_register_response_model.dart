class CitizenRegisterResponseModel {
  final String accessToken;
  final String tokenType;
  final int expiresInSeconds;
  final CitizenUserModel user;

  const CitizenRegisterResponseModel({
    required this.accessToken,
    required this.tokenType,
    required this.expiresInSeconds,
    required this.user,
  });

  factory CitizenRegisterResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return CitizenRegisterResponseModel(
      accessToken: json['accessToken'] as String,
      tokenType: json['tokenType'] as String,
      expiresInSeconds: json['expiresInSeconds'] as int,
      user: CitizenUserModel.fromJson(
        json['user'] as Map<String, dynamic>,
      ),
    );
  }
}

class CitizenUserModel {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String authProvider;
  final String role;
  final String accountStatus;
  final String? companyId;
  final String? companyName;
  final String? teamId;
  final String? teamName;
  final bool? teamActive;
  final String? approvedAt;

  const CitizenUserModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.authProvider,
    required this.role,
    required this.accountStatus,
    this.companyId,
    this.companyName,
    this.teamId,
    this.teamName,
    this.teamActive,
    this.approvedAt,
  });

  factory CitizenUserModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return CitizenUserModel(
      id: json['id'] as String,
      fullName: json['fullName'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      authProvider: json['authProvider'] as String,
      role: json['role'] as String,
      accountStatus: json['accountStatus'] as String,
      companyId: json['companyId'] as String?,
      companyName: json['companyName'] as String?,
      teamId: json['teamId'] as String?,
      teamName: json['teamName'] as String?,
      teamActive: json['teamActive'] is bool ? json['teamActive'] as bool : null,
      approvedAt: json['approvedAt'] as String?,
    );
  }
}