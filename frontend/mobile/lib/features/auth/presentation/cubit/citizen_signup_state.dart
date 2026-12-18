import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:equatable/equatable.dart';

enum CitizenSignupStatus { initial, invalid, valid, loading, success, failure }

class CitizenSignupState extends Equatable {
  const CitizenSignupState({
    this.status = CitizenSignupStatus.initial,
    this.fieldErrors = const {},
    this.passwordStrength = PasswordStrength.empty,
    this.generalError,
    this.registerResponse,
    this.isGoogleLoading = false,
  });

  final CitizenSignupStatus status;
  final Map<String, String> fieldErrors;
  final PasswordStrength passwordStrength;
  final String? generalError;
  final CitizenRegisterResponseModel? registerResponse;
  final bool isGoogleLoading;

  bool get isLoading => status == CitizenSignupStatus.loading;

  bool get isSuccess => status == CitizenSignupStatus.success;

  @override
  List<Object?> get props => [
    status,
    fieldErrors,
    passwordStrength,
    generalError,
    registerResponse,
    isGoogleLoading,
  ];
}
