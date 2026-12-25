import 'package:flutter/foundation.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/presentation/logic/google_auth_coordinator.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'citizen_signup_state.dart';

class CitizenSignupCubit extends Cubit<CitizenSignupState> {
  final CitizenAuthRepository repository;
  final TokenStorage? tokenStorage;
  final LoginRepository? loginRepository;
  final GoogleIdentityService _googleIdentityService;

  CitizenSignupCubit({
    required this.repository,
    this.tokenStorage,
    this.loginRepository,
    GoogleIdentityService? googleIdentityService,
  }) : _googleIdentityService =
           googleIdentityService ?? GoogleSignInIdentityService(),
       super(const CitizenSignupState());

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
      await tokenStorage?.saveAccessToken(response.accessToken);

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

  Future<void> signUpWithGoogle() async {
    final googleLoginRepo = loginRepository;
    final storage = tokenStorage;
    if (googleLoginRepo == null || storage == null) {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          generalError: 'Google Sign-In is unavailable right now.',
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    emit(
      CitizenSignupState(
        status: CitizenSignupStatus.loading,
        isGoogleLoading: true,
        passwordStrength: state.passwordStrength,
      ),
    );

    final outcome = await GoogleAuthCoordinator(
      googleIdentityService: _googleIdentityService,
      loginRepository: googleLoginRepo,
      tokenStorage: storage,
    ).execute();

    switch (outcome.status) {
      case GoogleAuthOutcomeStatus.canceled:
        emit(
          CitizenSignupState(
            status: CitizenSignupStatus.initial,
            passwordStrength: state.passwordStrength,
          ),
        );
      case GoogleAuthOutcomeStatus.success:
        emit(
          CitizenSignupState(
            status: CitizenSignupStatus.success,
            passwordStrength: state.passwordStrength,
            registerResponse: outcome.response,
          ),
        );
      case GoogleAuthOutcomeStatus.failure:
        emit(
          CitizenSignupState(
            status: CitizenSignupStatus.failure,
            generalError: outcome.message ?? 'Google Sign-In failed.',
            passwordStrength: state.passwordStrength,
          ),
        );
    }
  }

  void _handleDioError(DioException error) {
    final parsed = ProblemDetailParser.parse(error);

    debugPrint('========== CITIZEN SIGNUP DIO ERROR ==========');
    debugPrint('Dio Type: ${error.type}');
    debugPrint('HTTP Status: ${error.response?.statusCode}');
    debugPrint('Server Code: ${parsed?.code}');
    debugPrint('Server Detail: ${parsed?.detail}');
    debugPrint('==============================================');

    if (parsed == null) {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          generalError: 'Unable to connect to the server. Please try again.',
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    if (parsed.code == 'DUPLICATE_EMAIL') {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          fieldErrors: const {'email': 'Email is already registered.'},
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    if (parsed.code == 'VALIDATION_ERROR') {
      emit(
        CitizenSignupState(
          status: CitizenSignupStatus.failure,
          fieldErrors: parsed.fieldErrors,
          generalError: parsed.fieldErrors.isEmpty ? parsed.detail : null,
          passwordStrength: state.passwordStrength,
        ),
      );
      return;
    }

    emit(
      CitizenSignupState(
        status: CitizenSignupStatus.failure,
        generalError:
            parsed.detail ?? 'Registration failed. Please try again.',
        passwordStrength: state.passwordStrength,
      ),
    );
  }

  void reset() => emit(const CitizenSignupState());
}
