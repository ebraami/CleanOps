import 'package:clean_ops/core/utils/validators.dart';
import 'package:equatable/equatable.dart';

class ProfileState extends Equatable {
  const ProfileState({
    required this.email,
    required this.role,
    required this.baselineName,
    required this.baselinePhone,
    required this.fullName,
    required this.phone,
    this.hasValidated = false,
    this.fieldErrors = const {},
  });

  factory ProfileState.initial({
    required String email,
    required String role,
    required String fullName,
    required String phone,
  }) => ProfileState(
    email: email,
    role: role,
    baselineName: fullName,
    baselinePhone: phone,
    fullName: fullName,
    phone: phone,
  );

  final String email;
  final String role;
  final String baselineName;
  final String baselinePhone;
  final String fullName;
  final String phone;
  final bool hasValidated;
  final Map<String, String> fieldErrors;

  bool get hasEdits =>
      fullName.trim() != baselineName.trim() ||
      phone.trim() != baselinePhone.trim();

  Map<String, String> validateDraft() {
    final errors = <String, String>{};
    final nameError = Validators.fullName(fullName);
    final phoneError = Validators.profileOptionalPhone(phone);
    if (nameError != null) errors['fullName'] = nameError;
    if (phoneError != null) errors['phone'] = phoneError;
    return Map.unmodifiable(errors);
  }

  ProfileState copyWith({
    String? email,
    String? role,
    String? baselineName,
    String? baselinePhone,
    String? fullName,
    String? phone,
    bool? hasValidated,
    Map<String, String>? fieldErrors,
  }) => ProfileState(
    email: email ?? this.email,
    role: role ?? this.role,
    baselineName: baselineName ?? this.baselineName,
    baselinePhone: baselinePhone ?? this.baselinePhone,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    hasValidated: hasValidated ?? this.hasValidated,
    fieldErrors: fieldErrors ?? this.fieldErrors,
  );

  @override
  List<Object?> get props => [
    email,
    role,
    baselineName,
    baselinePhone,
    fullName,
    phone,
    hasValidated,
    fieldErrors,
  ];
}
