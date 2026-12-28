import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:dio/dio.dart';

enum GoogleAuthOutcomeStatus { success, canceled, failure }

class GoogleAuthOutcome {
  final GoogleAuthOutcomeStatus status;
  final CitizenRegisterResponseModel? response;
  final String? title;
  final String? message;

  const GoogleAuthOutcome._({
    required this.status,
    this.response,
    this.title,
    this.message,
  });

  const GoogleAuthOutcome.canceled()
    : this._(status: GoogleAuthOutcomeStatus.canceled);

  const GoogleAuthOutcome.success(CitizenRegisterResponseModel response)
    : this._(status: GoogleAuthOutcomeStatus.success, response: response);

  const GoogleAuthOutcome.failure({
    required String title,
    required String message,
  }) : this._(
         status: GoogleAuthOutcomeStatus.failure,
         title: title,
         message: message,
       );
}

/// Shared coordinator for Google authentication across Login and Citizen Signup.
class GoogleAuthCoordinator {
  final GoogleIdentityService googleIdentityService;
  final LoginRepository loginRepository;
  final TokenStorage tokenStorage;

  const GoogleAuthCoordinator({
    required this.googleIdentityService,
    required this.loginRepository,
    required this.tokenStorage,
  });

  Future<GoogleAuthOutcome> execute() async {
    try {
      final idToken = await googleIdentityService.authenticateAndGetIdToken();
      if (idToken == null) {
        return const GoogleAuthOutcome.canceled();
      }

      final response = await loginRepository.loginWithGoogle(idToken);
      final destination = AuthSessionNavigator.resolve(response.user);

      if (!destination.isAllowed) {
        await tokenStorage.deleteAccessToken();
        await googleIdentityService.signOut();
        return GoogleAuthOutcome.failure(
          title: destination.blockedTitle ?? 'Account Unavailable',
          message:
              destination.blockedMessage ??
              'This account cannot sign in on mobile.',
        );
      }

      await tokenStorage.saveAccessToken(response.accessToken);
      return GoogleAuthOutcome.success(response);
    } on GoogleIdentityException catch (error) {
      return GoogleAuthOutcome.failure(
        title: 'Google Sign-In',
        message: error.message,
      );
    } on DioException catch (error) {
      final parsed = ProblemDetailParser.parse(error);
      if (parsed == null) {
        final status = error.response?.statusCode;
        return GoogleAuthOutcome.failure(
          title: status != null ? 'Server Error' : 'Connection Error',
          message: status != null
              ? 'Server returned an unexpected error ($status). Please try again shortly.'
              : 'Unable to connect to the server. Please try again.',
        );
      }

      final code = parsed.code;
      if (code == 'INVALID_GOOGLE_TOKEN' || parsed.statusCode == 401) {
        return const GoogleAuthOutcome.failure(
          title: 'Google Sign-In Failed',
          message:
              'Google authentication could not be verified. Please try again.',
        );
      }

      if (code == 'FORBIDDEN' || parsed.statusCode == 403) {
        return GoogleAuthOutcome.failure(
          title: 'Access Denied',
          message:
              parsed.detail ??
              'This Google account cannot sign in as a citizen.',
        );
      }

      if (code == 'RATE_LIMIT_EXCEEDED' || parsed.statusCode == 429) {
        return GoogleAuthOutcome.failure(
          title: 'Too Many Attempts',
          message:
              parsed.detail ?? 'Too many login attempts. Please wait and retry.',
        );
      }

      return GoogleAuthOutcome.failure(
        title: 'Google Sign-In Failed',
        message: parsed.detail ?? 'Please try again.',
      );
    } catch (_) {
      return const GoogleAuthOutcome.failure(
        title: 'Google Sign-In Failed',
        message: 'Something went wrong. Please try again.',
      );
    }
  }
}
