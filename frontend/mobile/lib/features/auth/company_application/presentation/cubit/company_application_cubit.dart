import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/data/models/company_application_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'company_application_state.dart';

class CompanyApplicationCubit extends Cubit<CompanyApplicationState> {
  final CompanyApplicationRepository repository;
  final TokenStorage tokenStorage;

  CompanyApplicationCubit({
    required this.repository,
    required this.tokenStorage,
  }) : super(const CompanyApplicationState());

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
        Validators.matchesPassword(state.confirmPassword, state.password) ==
            null &&
        Validators.companyName(state.companyName) == null &&
        Validators.regionName(state.regionName) == null &&
        Validators.email(state.companyEmail) == null;

    final optionalFieldsAreValid =
        Validators.optionalPhone(state.phone) == null &&
        Validators.optionalPhone(state.companyPhone) == null &&
        Validators.maxLength(state.headquartersAddress, 255, 'Headquarters address') == null &&
        Validators.maxLength(state.registrationNumber, 100, 'Registration number') == null &&
        Validators.maxLength(state.description, 2000, 'Description') == null;

    return requiredFieldsAreValid &&
        optionalFieldsAreValid &&
        state.maxOperationsManagers >= 1 &&
        state.maxTeamMembers >= 1;
  }

  void validateForm() {
    emit(state.copyWith(isFormValid: _validateForm(state), clearError: true));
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
    if (isClosed || state.status == CompanyApplicationStatus.submitting) return;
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

    emit(updatedState.copyWith(isFormValid: _validateForm(updatedState)));
  }

  // Submit Company Application

  Future<void> submitApplication() async {
    if (state.status == CompanyApplicationStatus.submitting) return;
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

    try {
      final request = CompanyApplicationRequestModel(
        fullName: state.fullName.trim(),
        email: state.email.trim(),
        password: state.password,
        phone: state.phone.trim().isEmpty ? null : state.phone.trim(),
        companyName: state.companyName.trim(),
        regionName: state.regionName.trim(),
        headquartersAddress: state.headquartersAddress.trim(),
        description: state.description.trim(),
        registrationNo: state.registrationNumber.trim(),
        contactEmail: state.companyEmail.trim(),
        contactPhone: state.companyPhone.trim().isEmpty
            ? null
            : state.companyPhone.trim(),
        maxOpsManagers: state.maxOperationsManagers,
        maxTeamMembers: state.maxTeamMembers,
      );

      final response = await repository.submitApplication(request);

      await tokenStorage.saveAccessToken(response.accessToken);
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyApplicationStatus.success,
          clearError: true,
        ),
      );
    } on DioException catch (error) {
      if (isClosed) return;
      _handleDioError(error);
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CompanyApplicationStatus.failure,
          errorMessage: 'Something went wrong. Please try again.',
        ),
      );
    }
  }

  // API Error Handling

  void _handleDioError(DioException error) {
    final parsed = ProblemDetailParser.parse(error);

    if (parsed == null) {
      final status = error.response?.statusCode;
      emit(
        state.copyWith(
          status: CompanyApplicationStatus.failure,
          errorMessage: status != null
              ? 'Server error ($status). Please try again shortly.'
              : 'Unable to connect to the server. Please try again.',
        ),
      );
      return;
    }

    if (parsed.code == 'DUPLICATE_EMAIL') {
      emit(
        state.copyWith(
          status: CompanyApplicationStatus.failure,
          errorMessage: 'Email is already registered.',
        ),
      );
      return;
    }

    if (parsed.code == 'VALIDATION_ERROR') {
      final validationMessage = parsed.fieldErrors.isNotEmpty
          ? parsed.fieldErrors.entries
              .map((entry) => '${_friendlyField(entry.key)}: ${entry.value}')
              .join('\n')
          : null;

      emit(
        state.copyWith(
          status: CompanyApplicationStatus.failure,
          errorMessage:
              validationMessage ??
              parsed.detail ??
              'Please check the submitted information.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: CompanyApplicationStatus.failure,
        errorMessage: parsed.detail ?? 'Application submission failed.',
      ),
    );
  }

  static String _friendlyField(String raw) => switch (raw) {
    'fullName' => 'Full name',
    'email' => 'Email address',
    'phone' => 'Phone number',
    'password' => 'Password',
    'companyName' => 'Company name',
    'regionName' => 'Region name',
    'headquartersAddress' => 'Headquarters address',
    'registrationNo' => 'Registration number',
    'description' => 'Description',
    'contactEmail' => 'Company contact email',
    'contactPhone' => 'Company contact phone',
    'maxOpsManagers' => 'Max Operations Managers',
    'maxTeamMembers' => 'Max Team Members',
    _ => raw,
  };

  void resetForm() {
    emit(const CompanyApplicationState());
  }
}
