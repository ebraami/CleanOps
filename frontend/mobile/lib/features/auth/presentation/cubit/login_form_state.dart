import 'package:equatable/equatable.dart';

enum LoginFormStatus { initial, invalid, valid }

class LoginFormState extends Equatable {
  const LoginFormState({
    this.status = LoginFormStatus.initial,
    this.fieldErrors = const {},
  });

  final LoginFormStatus status;
  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => [status, fieldErrors];
}
