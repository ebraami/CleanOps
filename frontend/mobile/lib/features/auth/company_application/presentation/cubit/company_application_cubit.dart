
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/core/utils/validators.dart';
import 'company_application_state.dart';

class CompanyApplicationCubit extends Cubit<CompanyApplicationState> {
  CompanyApplicationCubit() : super(const CompanyApplicationState());

  // Manager Account

  void updateFullName(String value) {
    _update(fullName: value);
  }

  void updateEmail(String value) {
    _update(email: value);
  }

  void updatePhone(String value) {
    _update(phone: value);
  }

  void updatePassword(String value) {
    _update(password: value);
  }

  void updateConfirmPassword(String value) {
    _update(confirmPassword: value);
  }

  // Company Details

  void updateCompanyName(String value) {
    _update(companyName: value);
  }

  void updateRegionName(String value) {
    _update(regionName: value);
  }

  void updateCompanyEmail(String value) {
    _update(companyEmail: value);
  }

  void updateCompanyPhone(String value) {
    _update(companyPhone: value);
  }

  void updateHeadquartersAddress(String value) {
    _update(headquartersAddress: value);
  }

  void updateRegistrationNumber(String value) {
    _update(registrationNumber: value);
  }

  void updateDescription(String value) {
    _update(description: value);
  }

  // Capacity

  void updateMaxOperationsManagers(int value) {
    if (value < 1) return;
    _update(maxOperationsManagers: value);
  }

  void updateMaxTeamMembers(int value) {
    if (value < 1) return;
    _update(maxTeamMembers: value);
  }

  // Validation

  bool _validateForm(CompanyApplicationState state) {
    final requiredFieldsAreValid =
        Validators.fullName(state.fullName) == null &&
        Validators.email(state.email) == null &&
        Validators.password(state.password) == null &&
        Validators.matchesPassword(
              state.confirmPassword,
              state.password,
            ) ==
            null &&
        Validators.notEmpty(state.companyName) == null &&
        Validators.notEmpty(state.regionName) == null &&
        Validators.email(state.companyEmail) == null;

    final optionalFieldsAreValid =
        Validators.optionalPhone(state.phone) == null &&
        Validators.optionalPhone(state.companyPhone) == null;

    return requiredFieldsAreValid &&
        optionalFieldsAreValid &&
        state.maxOperationsManagers >= 1 &&
        state.maxTeamMembers >= 1;
  }

  void validateForm() {
    emit(
      state.copyWith(
        isFormValid: _validateForm(state),
        clearError: true,
      ),
    );
  }

  // Update State

  void _update({
    String? fullName,
    String? email,
    String? phone,
    String? password,
    String? confirmPassword,
    String? companyName,
    String? regionName,
    String? companyEmail,
    String? companyPhone,
    String? headquartersAddress,
    String? registrationNumber,
    String? description,
    int? maxOperationsManagers,
    int? maxTeamMembers,
  }) {
    final updatedState = state.copyWith(
      status: CompanyApplicationStatus.initial,
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
      confirmPassword: confirmPassword,
      companyName: companyName,
      regionName: regionName,
      companyEmail: companyEmail,
      companyPhone: companyPhone,
      headquartersAddress: headquartersAddress,
      registrationNumber: registrationNumber,
      description: description,
      maxOperationsManagers: maxOperationsManagers,
      maxTeamMembers: maxTeamMembers,
      clearError: true,
    );

    emit(
      updatedState.copyWith(
        isFormValid: _validateForm(updatedState),
      ),
    );
  }

  // Temporary Local Submission (No Backend)

  Future<void> submitApplication() async {
    if (!_validateForm(state)) {
      emit(state.copyWith(isFormValid: false));
      return;
    }

    emit(
      state.copyWith(
        status: CompanyApplicationStatus.submitting,
        clearError: true,
      ),
    );

    // Temporary simulation until backend integration.
    await Future.delayed(const Duration(milliseconds: 800));

    emit(
      state.copyWith(
        status: CompanyApplicationStatus.success,
      ),
    );
  }

  void resetForm() {
    emit(const CompanyApplicationState());
  }
}
