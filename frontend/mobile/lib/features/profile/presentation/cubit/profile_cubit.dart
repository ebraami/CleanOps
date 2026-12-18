import 'package:clean_ops/features/profile/presentation/cubit/profile_state.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(ProfileDisplayData user)
    : super(
        ProfileState.initial(
          email: user.email,
          role: user.role,
          fullName: user.fullName,
          phone: user.phone ?? '',
        ),
      );

  void updateDraft({required String fullName, required String phone}) {
    final updated = state.copyWith(fullName: fullName, phone: phone);
    emit(
      updated.copyWith(
        fieldErrors: state.hasValidated
            ? updated.validateDraft()
            : const <String, String>{},
      ),
    );
  }

  bool validateDraft() {
    final errors = state.validateDraft();
    emit(state.copyWith(hasValidated: true, fieldErrors: errors));
    return errors.isEmpty;
  }

  void synchronizeUser(ProfileDisplayData user) {
    final nextPhone = user.phone ?? '';
    final identityChanged =
        user.email != state.email || user.role != state.role;
    if (identityChanged || !state.hasEdits) {
      emit(
        ProfileState.initial(
          email: user.email,
          role: user.role,
          fullName: user.fullName,
          phone: nextPhone,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        baselineName: user.fullName,
        baselinePhone: nextPhone,
        email: user.email,
        role: user.role,
      ),
    );
  }

  void resetDraft() => emit(
    state.copyWith(
      fullName: state.baselineName,
      phone: state.baselinePhone,
      hasValidated: false,
      fieldErrors: const {},
    ),
  );
}
