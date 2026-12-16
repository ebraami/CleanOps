import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:equatable/equatable.dart';

enum CitizenSignupStatus { initial, invalid, valid }

class CitizenSignupState extends Equatable {
  const CitizenSignupState({
    this.status = CitizenSignupStatus.initial,
    this.fieldErrors = const {},
    this.passwordStrength = PasswordStrength.empty,
  });

  final CitizenSignupStatus status;
  final Map<String, String> fieldErrors;
  final PasswordStrength passwordStrength;

  @override
  List<Object?> get props => [status, fieldErrors, passwordStrength];
}
