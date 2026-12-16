import 'package:clean_ops/core/di/dependency_injection.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DependencyInjection container;

  setUp(() {
    container = DependencyInjection();
    configureDependencies(container);
  });

  test('registers feature Cubits as factories', () async {
    final loginOne = container.get<LoginFormCubit>();
    final loginTwo = container.get<LoginFormCubit>();
    final signupOne = container.get<CitizenSignupCubit>();
    final signupTwo = container.get<CitizenSignupCubit>();

    expect(loginOne, isA<LoginFormCubit>());
    expect(signupOne, isA<CitizenSignupCubit>());
    expect(identical(loginOne, loginTwo), isFalse);
    expect(identical(signupOne, signupTwo), isFalse);

    await loginOne.close();
    await loginTwo.close();
    await signupOne.close();
    await signupTwo.close();
  });

  test('creates ProfileCubit with its required display model', () async {
    const user = ProfileDisplayData(
      fullName: 'Mariyam Ayman',
      email: 'mariyam@example.com',
      role: 'CITIZEN',
      accountStatus: 'ACTIVE',
      authProvider: 'LOCAL',
    );

    final profileCubit = container.get<ProfileCubit>(argument: user);
    expect(profileCubit.state.fullName, 'Mariyam Ayman');
    await profileCubit.close();
  });

  test('fails with a clear message if ProfileCubit has no model', () {
    expect(() => container.get<ProfileCubit>(), throwsA(isA<ArgumentError>()));
  });

  test('configureDependencies is safe to call more than once', () {
    expect(() => configureDependencies(container), returnsNormally);
  });
}
