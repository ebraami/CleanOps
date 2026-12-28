import 'package:clean_ops/core/utils/validators.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'login_form_state.dart';

class LoginFormCubit extends Cubit<LoginFormState> {
  LoginFormCubit() : super(const LoginFormState());

  bool validate({required String email, required String password}) {
    final errors = <String, String>{};
    final emailError = Validators.email(email);
    final passwordError = Validators.loginPassword(password);

    if (emailError != null) errors['email'] = emailError;
    if (passwordError != null) errors['password'] = passwordError;

    emit(
      LoginFormState(
        status: errors.isEmpty
            ? LoginFormStatus.valid
            : LoginFormStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
      ),
    );
    return errors.isEmpty;
  }

  void fieldChanged(String field) {
    if (!state.fieldErrors.containsKey(field)) return;
    final errors = Map<String, String>.of(state.fieldErrors)..remove(field);
    emit(
      LoginFormState(
        status: errors.isEmpty
            ? LoginFormStatus.initial
            : LoginFormStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
      ),
    );
  }

  void reset() => emit(const LoginFormState());
}
