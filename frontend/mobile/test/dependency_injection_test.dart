import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('registers feature Cubits as factories', () async {
    final loginOne = getIt<LoginFormCubit>();
    final loginTwo = getIt<LoginFormCubit>();

    final signupOne = getIt<CitizenSignupCubit>();
    final signupTwo = getIt<CitizenSignupCubit>();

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

    final profileCubit = getIt<ProfileCubit>(param1: user);

    expect(profileCubit.state.fullName, 'Mariyam Ayman');

    await profileCubit.close();
  });

  test('fails if ProfileCubit has no model', () {
    expect(() => getIt<ProfileCubit>(), throwsA(anything));
  });

  test('configureDependencies is safe to call more than once', () {
    expect(() => configureDependencies(), returnsNormally);
  });
  test(
    'SharedAssignmentRepository is the same registered singleton instance',
    () {
      final first = getIt<SharedAssignmentRepository>();
      final second = getIt<SharedAssignmentRepository>();
      expect(identical(first, second), isTrue);
    },
  );
}
