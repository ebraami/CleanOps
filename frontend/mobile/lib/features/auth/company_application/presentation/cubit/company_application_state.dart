import 'package:equatable/equatable.dart';

enum CompanyApplicationStatus { initial, submitting, success, failure }

class CompanyApplicationState extends Equatable {
  const CompanyApplicationState({
    this.status = CompanyApplicationStatus.initial,

    // Manager Account
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.confirmPassword = '',

    // Company Details
    this.companyName = '',
    this.regionName = '',
    this.companyEmail = '',
    this.companyPhone = '',
    this.headquartersAddress = '',
    this.registrationNumber = '',
    this.description = '',

    // Capacity
    this.maxOperationsManagers = 1,
    this.maxTeamMembers = 1,

    // Validation
    this.isFormValid = false,
    this.errorMessage,
  });

  final CompanyApplicationStatus status;

  final String fullName;
  final String email;
  final String phone;
  final String password;
  final String confirmPassword;

  final String companyName;
  final String regionName;
  final String companyEmail;
  final String companyPhone;
  final String headquartersAddress;
  final String registrationNumber;
  final String description;

  final int maxOperationsManagers;
  final int maxTeamMembers;

  final bool isFormValid;
  final String? errorMessage;

  CompanyApplicationState copyWith({
    CompanyApplicationStatus? status,
    String? fullName,
    String? email,
    String? phone,
    String? password,
    String? confirmPassword,
    String? companyName,
    String? regionName,
    String? companyEmail,
    String? companyPhone,
    String? headquartersAddress,
    String? registrationNumber,
    String? description,
    int? maxOperationsManagers,
    int? maxTeamMembers,
    bool? isFormValid,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CompanyApplicationState(
      status: status ?? this.status,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      confirmPassword: confirmPassword ?? this.confirmPassword,
      companyName: companyName ?? this.companyName,
      regionName: regionName ?? this.regionName,
      companyEmail: companyEmail ?? this.companyEmail,
      companyPhone: companyPhone ?? this.companyPhone,
      headquartersAddress: headquartersAddress ?? this.headquartersAddress,
      registrationNumber: registrationNumber ?? this.registrationNumber,
      description: description ?? this.description,
      maxOperationsManagers:
          maxOperationsManagers ?? this.maxOperationsManagers,
      maxTeamMembers: maxTeamMembers ?? this.maxTeamMembers,
      isFormValid: isFormValid ?? this.isFormValid,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    fullName,
    email,
    phone,
    password,
    confirmPassword,
    companyName,
    regionName,
    companyEmail,
    companyPhone,
    headquartersAddress,
    registrationNumber,
    description,
    maxOperationsManagers,
    maxTeamMembers,
    isFormValid,
    errorMessage,
  ];
}
