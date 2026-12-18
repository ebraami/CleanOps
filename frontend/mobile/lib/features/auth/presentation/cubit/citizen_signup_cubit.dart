import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'citizen_signup_state.dart';

class CitizenSignupCubit extends Cubit<CitizenSignupState> {
  final CitizenAuthRepository repository;

  CitizenSignupCubit({required this.repository})
    : super(const CitizenSignupState());

  static const termsError =
      'Please accept the Terms of Service and Privacy Policy.';

  void updatePassword(String password) {
    final errors = Map<String, String>.of(state.fieldErrors);

    if (Validators.password(password) == null) {
      errors.remove('password');
    }

    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.initial
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: PasswordStrengthEvaluator.evaluate(password),
      ),
    );
  }

  void fieldChanged(String field) {
    if (!state.fieldErrors.containsKey(field)) return;

    final errors = Map<String, String>.of(state.fieldErrors)..remove(field);

    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.initial
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: state.passwordStrength,
      ),
    );
  }

  bool validate({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
    required bool termsAccepted,
  }) {
    final errors = <String, String>{};

    final nameError = Validators.fullName(fullName);
    final emailError = Validators.email(email);
    final phoneError = Validators.optionalPhone(phone);
    final passwordError = Validators.password(password);
    final confirmError = Validators.matchesPassword(confirmPassword, password);

    if (nameError != null) errors['fullName'] = nameError;
    if (emailError != null) errors['email'] = emailError;
    if (phoneError != null) errors['phone'] = phoneError;
    if (passwordError != null) errors['password'] = passwordError;
    if (confirmError != null) {
      errors['confirmPassword'] = confirmError;
    }
    if (!termsAccepted) errors['terms'] = termsError;

    emit(
      CitizenSignupState(
        status: errors.isEmpty
            ? CitizenSignupStatus.valid
            : CitizenSignupStatus.invalid,
        fieldErrors: Map.unmodifiable(errors),
        passwordStrength: PasswordStrengthEvaluator.evaluate(password),
      ),
    );

    return errors.isEmpty;
  }

  Future<void> registerCitizen({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    emit(
      CitizenSignupState(
        status: CitizenSignupStatus.loading,
        passwordStrength: state.passwordStrength,
      ),
    );

    try {
      final request = CitizenRegisterRequestModel(
        fullName: fullName,
        email: email,
        password: password,
        phone: phone,
      );

      final response = await repository.registerCitizen(request);

      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.success,
          passwordStrength: state.passwordStrength,
          registerResponse: response,
        ),
      );
    } on DioException catch (error) {
      _handleDioError(error);
    } catch (error, stackTrace) {
      debugPrint('========== CITIZEN SIGNUP ERROR ==========');
      debugPrint('Error: $error');
      debugPrint('StackTrace: $stackTrace');
      debugPrint('==========================================');

      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          generalError: 'Something went wrong. Please try again.',
          passwordStrength: state.passwordStrength,
        ),
      );
    }
  }

  void _handleDioError(DioException error) {
    dynamic responseData = error.response?.data;

    debugPrint('========== CITIZEN SIGNUP DIO ERROR ==========');
    debugPrint('Dio Type: ${error.type}');
    debugPrint('Message: ${error.message}');
    debugPrint('HTTP Status: ${error.response?.statusCode}');
    debugPrint(
      'Content-Type: ${error.response?.headers.value('content-type')}',
    );
    debugPrint('Response Data Type: ${responseData.runtimeType}');

    if (responseData is String) {
      try {
        responseData = jsonDecode(responseData);
      } catch (parseError) {
        debugPrint('JSON Parse Error: $parseError');
        responseData = null;
      }
    }

    if (responseData is Map) {
      final data = Map<String, dynamic>.from(responseData);

      debugPrint('Server Code: ${data['code']}');
      debugPrint('Server Detail: ${data['detail']}');
    } else {
      debugPrint('Response is not a JSON Map.');
    }

    debugPrint('==============================================');

    if (responseData is! Map) {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          generalError: 'Unable to connect to the server. Please try again.',
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    final data = Map<String, dynamic>.from(responseData);
    final code = data['code']?.toString();
    final detail = data['detail']?.toString();

    if (code == 'DUPLICATE_EMAIL') {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          fieldErrors: const {'email': 'Email is already registered.'},
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    if (code == 'VALIDATION_ERROR') {
      final rawErrors = data['fieldErrors'];
      final fieldErrors = <String, String>{};

      if (rawErrors is Map) {
        for (final entry in rawErrors.entries) {
          fieldErrors[entry.key.toString()] = entry.value.toString();
        }
      }

      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          fieldErrors: Map.unmodifiable(fieldErrors),
          generalError: fieldErrors.isEmpty ? detail : null,
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    emit(
      CitizenSignupState(
        status: CitizenSignupStatus.failure,
        generalError: detail ?? 'Registration failed. Please try again.',
        passwordStrength: state.passwordStrength,
      ),
    );
  }

  void reset() => emit(const CitizenSignupState());
}
