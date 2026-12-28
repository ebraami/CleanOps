import 'dart:async';

import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/errors/auth_notice_type.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/presentation/logic/google_auth_coordinator.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_login_state.dart';

class AuthLoginCubit extends Cubit<AuthLoginState> {
  final LoginRepository repository;
  final TokenStorage tokenStorage;
  final GoogleIdentityService googleIdentityService;
  Timer? _rateLimitTimer;

  AuthLoginCubit({
    required this.repository,
    required this.tokenStorage,
    GoogleIdentityService? googleIdentityService,
  }) : googleIdentityService =
           googleIdentityService ?? GoogleSignInIdentityService(),
       super(const AuthLoginState());

  Future<void> login({required String email, required String password}) async {
    if (state.isLoading || state.isRateLimited) return;
    emit(const AuthLoginState(status: AuthLoginStatus.loading));

    try {
      final request = LoginRequestModel(
        email: email.trim(),
        password: password,
      );

      final response = await repository.login(request);
      if (isClosed) return;
      final destination = AuthSessionNavigator.resolve(response.user);

      if (!destination.isAllowed) {
        await tokenStorage.deleteAccessToken();
        if (isClosed) return;
        emit(
          AuthLoginState(
            status: AuthLoginStatus.failure,
            banner: AuthBannerContent(
              title: destination.blockedTitle ?? 'Access Unavailable',
              message:
                  destination.blockedMessage ??
                  'This account cannot sign in on mobile.',
              type: AuthNoticeType.warning,
            ),
          ),
        );
        return;
      }

      await tokenStorage.saveAccessToken(response.accessToken);
      if (isClosed) return;

      emit(
        AuthLoginState(
          status: AuthLoginStatus.success,
          loginResponse: response,
        ),
      );
    } on DioException catch (error) {
      if (isClosed) return;
      _handleDioError(error);
    } catch (_) {
      if (isClosed) return;
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Something went wrong',
            message: 'Please try again.',
            type: AuthNoticeType.error,
          ),
        ),
      );
    }
  }

  Future<void> loginWithGoogle() async {
    if (state.isLoading || state.isRateLimited) return;
    emit(
      const AuthLoginState(
        status: AuthLoginStatus.loading,
        isGoogleLoading: true,
      ),
    );

    final outcome = await GoogleAuthCoordinator(
      googleIdentityService: googleIdentityService,
      loginRepository: repository,
      tokenStorage: tokenStorage,
    ).execute();
    if (isClosed) return;

    switch (outcome.status) {
      case GoogleAuthOutcomeStatus.canceled:
        emit(const AuthLoginState());
      case GoogleAuthOutcomeStatus.success:
        emit(
          AuthLoginState(
            status: AuthLoginStatus.success,
            loginResponse: outcome.response,
          ),
        );
      case GoogleAuthOutcomeStatus.failure:
        emit(
          AuthLoginState(
            status: AuthLoginStatus.failure,
            banner: AuthBannerContent(
              title: outcome.title ?? 'Google Sign-In Failed',
              message: outcome.message ?? 'Please try again.',
              type: AuthNoticeType.error,
            ),
          ),
        );
    }
  }

  void _handleDioError(DioException error) {
    final parsed = ProblemDetailParser.parse(error);

    if (parsed == null) {
      final status = error.response?.statusCode;
      emit(
        AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: status != null ? 'Server Error' : 'Connection Error',
            message: status != null
                ? 'Server returned an unexpected error ($status). Please try again shortly.'
                : 'Unable to connect to the server. Please try again.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    final code = parsed.code;
    final detail = parsed.detail;

    if (code == 'INVALID_CREDENTIALS') {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Login Failed',
            message: 'Invalid email or password.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    if (code == 'RATE_LIMIT_EXCEEDED' || parsed.statusCode == 429) {
      final retryHeader = error.response?.headers.value('retry-after');
      final retrySeconds = (int.tryParse(retryHeader ?? '') ?? 60).clamp(1, 900);
      _startRateLimitTimer(
        seconds: retrySeconds,
        message:
            detail ??
            'Too many login attempts. Please wait before trying again.',
      );
      return;
    }

    final normalizedDetail = detail?.toLowerCase() ?? '';
    if (code == 'APPLICATION_WITHDRAWN' ||
        (parsed.statusCode == 403 && normalizedDetail.contains('withdrawn'))) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Application Withdrawn',
            message: 'You withdrew your company application.',
            type: AuthNoticeType.warning,
          ),
        ),
      );
      return;
    }

    if (code == 'ACCOUNT_PENDING_APPROVAL' ||
        (parsed.statusCode == 403 && normalizedDetail.contains('pending'))) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Awaiting Approval',
            message:
                'Your account is still pending approval. Please check back later.',
            type: AuthNoticeType.warning,
          ),
        ),
      );
      return;
    }

    if (code == 'ACCOUNT_DELETED' ||
        ((parsed.statusCode == 403 || parsed.statusCode == 401) &&
            normalizedDetail.contains('deleted'))) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Account Deleted',
            message:
                'This account has been deleted. Create a new account or contact support.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    if (parsed.statusCode == 403 && normalizedDetail.contains('rejected')) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Application Rejected',
            message: 'Your application was rejected. Contact support.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    if (parsed.statusCode == 403 && normalizedDetail.contains('suspended')) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Account Suspended',
            message:
                'This account is suspended. Contact CleanOps support for help.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    emit(
      AuthLoginState(
        status: AuthLoginStatus.failure,
        banner: AuthBannerContent(
          title: 'Login Failed',
          message: detail ?? 'Please try again.',
          type: AuthNoticeType.error,
        ),
      ),
    );
  }

  void _startRateLimitTimer({required int seconds, required String message}) {
    _rateLimitTimer?.cancel();
    var remaining = seconds;
    emit(
      AuthLoginState(
        status: AuthLoginStatus.failure,
        rateLimitSecondsRemaining: remaining,
        banner: AuthBannerContent(
          title: 'Too Many Attempts',
          message: message,
          type: AuthNoticeType.warning,
        ),
      ),
    );
    _rateLimitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
        return;
      }
      remaining -= 1;
      if (remaining <= 0) {
        timer.cancel();
        emit(const AuthLoginState());
      } else {
        emit(
          AuthLoginState(
            status: AuthLoginStatus.failure,
            rateLimitSecondsRemaining: remaining,
            banner: AuthBannerContent(
              title: 'Too Many Attempts',
              message: message,
              type: AuthNoticeType.warning,
            ),
          ),
        );
      }
    });
  }

  void reset() {
    _rateLimitTimer?.cancel();
    emit(const AuthLoginState());
  }

  @override
  Future<void> close() {
    _rateLimitTimer?.cancel();
    return super.close();
  }
}
