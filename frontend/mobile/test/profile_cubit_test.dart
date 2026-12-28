import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:flutter_test/flutter_test.dart';

ProfileDisplayData profile({
  String fullName = 'Mariyam Ayman',
  String email = 'mariyam@example.com',
  String phone = '+201001234567',
  String role = 'CITIZEN',
}) => ProfileDisplayData(
  fullName: fullName,
  email: email,
  role: role,
  accountStatus: 'ACTIVE',
  authProvider: 'LOCAL',
  phone: phone,
);

void main() {
  late ProfileCubit cubit;

  setUp(() => cubit = ProfileCubit(profile()));
  tearDown(() async => cubit.close());

  test('tracks draft changes and validates name and phone', () {
    expect(cubit.state.hasEdits, isFalse);
    cubit.updateDraft(fullName: 'M', phone: '123');
    expect(cubit.state.hasEdits, isTrue);
    expect(cubit.validateDraft(), isFalse);
    expect(cubit.state.fieldErrors.keys, contains('fullName'));

    cubit.updateDraft(fullName: 'Mariyam Ayman', phone: 'alternate contact');
    expect(cubit.validateDraft(), isFalse);
    expect(cubit.state.fieldErrors.keys, contains('phone'));

    cubit.updateDraft(fullName: 'Mariyam Ayman', phone: '+201112223333');
    expect(cubit.validateDraft(), isTrue);
  });

  test('synchronizes server values when the draft is clean', () {
    cubit.synchronizeUser(
      profile(fullName: 'Updated Name', phone: '+201223334444'),
    );
    expect(cubit.state.fullName, 'Updated Name');
    expect(cubit.state.phone, '+201223334444');
    expect(cubit.state.hasEdits, isFalse);
  });

  test('preserves an edited draft during same-account synchronization', () {
    cubit.updateDraft(fullName: 'Local Draft', phone: '+201112223333');
    cubit.synchronizeUser(profile(fullName: 'Server Refresh'));

    expect(cubit.state.fullName, 'Local Draft');
    expect(cubit.state.baselineName, 'Server Refresh');
    expect(cubit.state.hasEdits, isTrue);
  });

  test('resets the draft when the account identity changes', () {
    cubit.updateDraft(fullName: 'Local Draft', phone: 'draft phone');
    cubit.synchronizeUser(
      profile(fullName: 'New User', email: 'new@example.com'),
    );

    expect(cubit.state.fullName, 'New User');
    expect(cubit.state.email, 'new@example.com');
    expect(cubit.state.hasEdits, isFalse);
  });
}
