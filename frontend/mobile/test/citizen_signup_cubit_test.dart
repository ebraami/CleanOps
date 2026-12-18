import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_state.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCitizenAuthRepository implements CitizenAuthRepository {
  @override
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  ) {
    throw UnimplementedError();
  }
}

void main() {
  late CitizenSignupCubit cubit;

  setUp(() {
    cubit = CitizenSignupCubit(repository: FakeCitizenAuthRepository());
  });

  tearDown(() async => cubit.close());

  test('accepts numeric passwords and an empty optional phone', () {
    expect(
      cubit.validate(
        fullName: 'Ayman Beshoy',
        email: 'ayman@example.com',
        phone: '',
        password: '12345678',
        confirmPassword: '12345678',
        termsAccepted: true,
      ),
      isTrue,
    );

    expect(cubit.state.status, CitizenSignupStatus.valid);
    expect(cubit.state.passwordStrength, PasswordStrength.fair);
  });

  test(
    'reports confirmation and terms errors without retaining credentials',
    () {
      expect(
        cubit.validate(
          fullName: 'Ayman Beshoy',
          email: 'ayman@example.com',
          phone: '',
          password: '12345678',
          confirmPassword: '87654321',
          termsAccepted: false,
        ),
        isFalse,
      );

      expect(cubit.state.fieldErrors, contains('confirmPassword'));
      expect(cubit.state.fieldErrors, contains('terms'));
      expect(cubit.state.toString(), isNot(contains('12345678')));
    },
  );

  test('updates password strength and clears its error when corrected', () {
    cubit.validate(
      fullName: 'Ayman Beshoy',
      email: 'ayman@example.com',
      phone: '',
      password: 'short',
      confirmPassword: 'short',
      termsAccepted: true,
    );

    expect(cubit.state.fieldErrors, contains('password'));

    cubit.updatePassword('CleanOps#2026');

    expect(cubit.state.passwordStrength, PasswordStrength.strong);
    expect(cubit.state.fieldErrors, isNot(contains('password')));
  });
}
