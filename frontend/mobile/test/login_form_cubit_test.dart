import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LoginFormCubit cubit;

  setUp(() => cubit = LoginFormCubit());
  tearDown(() async => cubit.close());

  test('accepts a valid email and an eight-character numeric password', () {
    expect(
      cubit.validate(email: 'person@example.com', password: '12345678'),
      isTrue,
    );
    expect(cubit.state.status, LoginFormStatus.valid);
    expect(cubit.state.fieldErrors, isEmpty);
  });

  test('reports field-specific errors and clears a corrected field', () {
    expect(cubit.validate(email: 'not-an-email', password: ''), isFalse);
    expect(cubit.state.fieldErrors.keys, containsAll(['email', 'password']));

    cubit.fieldChanged('email');
    expect(cubit.state.fieldErrors, isNot(contains('email')));

    // Legacy <8-char passwords are allowed on Login (#115).
    expect(
      cubit.validate(email: 'person@example.com', password: 'short'),
      isTrue,
    );
    expect(cubit.state.status, LoginFormStatus.valid);
  });

  test('enforces the password maximum of 128 characters', () {
    expect(
      cubit.validate(
        email: 'person@example.com',
        password: List.filled(129, 'x').join(),
      ),
      isFalse,
    );
    expect(cubit.state.fieldErrors, contains('password'));
  });
}
