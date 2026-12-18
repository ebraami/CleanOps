import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';

class CompanyApplicationResponseModel {
  final String accessToken;
  final String tokenType;
  final int expiresInSeconds;
  final CitizenUserModel user;
  final CompanyApplicationDataModel application;

  const CompanyApplicationResponseModel({
    required this.accessToken,
    required this.tokenType,
    required this.expiresInSeconds,
    required this.user,
    required this.application,
  });

  factory CompanyApplicationResponseModel.fromJson(Map<String, dynamic> json) {
    return CompanyApplicationResponseModel(
      accessToken: json['accessToken'] as String,
      tokenType: json['tokenType'] as String,
      expiresInSeconds: json['expiresInSeconds'] as int,
      user: CitizenUserModel.fromJson(
        Map<String, dynamic>.from(json['user'] as Map),
      ),
      application: CompanyApplicationDataModel.fromJson(
        Map<String, dynamic>.from(json['application'] as Map),
      ),
    );
  }
}

class CompanyApplicationDataModel {
  final String id;
  final String status;
  final String companyName;
  final String submittedAt;

  const CompanyApplicationDataModel({
    required this.id,
    required this.status,
    required this.companyName,
    required this.submittedAt,
  });

  factory CompanyApplicationDataModel.fromJson(Map<String, dynamic> json) {
    return CompanyApplicationDataModel(
      id: json['id'] as String,
      status: json['status'] as String,
      companyName: json['companyName'] as String,
      submittedAt: json['submittedAt'] as String,
    );
  }
}
