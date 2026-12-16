import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'citizen_signup_state.dart';

class CitizenSignupCubit extends Cubit<CitizenSignupState> {
  CitizenSignupCubit() : super(const CitizenSignupState());

  static const termsError =
      'Please accept the Terms of Service and Privacy Policy.';

  void updatePassword(String password) {
    final errors = Map<String, String>.of(state.fieldErrors);
    if (Validators.password(password) == null) errors.remove('password');
    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.initial
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: PasswordStrengthEvaluator.evaluate(password),
      ),
    );
  }

  void fieldChanged(String field) {
    if (!state.fieldErrors.containsKey(field)) return;
    final errors = Map<String, String>.of(state.fieldErrors)..remove(field);
    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.initial
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: state.passwordStrength,
      ),
    );
  }

  bool validate({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
    required bool termsAccepted,
  }) {
    final errors = <String, String>{};
    final nameError = Validators.fullName(fullName);
    final emailError = Validators.email(email);
    final phoneError = Validators.optionalPhone(phone);
    final passwordError = Validators.password(password);
    final confirmError = Validators.matchesPassword(confirmPassword, password);

    if (nameError != null) errors['fullName'] = nameError;
    if (emailError != null) errors['email'] = emailError;
    if (phoneError != null) errors['phone'] = phoneError;
    if (passwordError != null) errors['password'] = passwordError;
    if (confirmError != null) errors['confirmPassword'] = confirmError;
    if (!termsAccepted) errors['terms'] = termsError;

    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.valid
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: PasswordStrengthEvaluator.evaluate(password),
      ),
    );
    return errors.isEmpty;
  }

  void reset() => emit(const CitizenSignupState());
}
