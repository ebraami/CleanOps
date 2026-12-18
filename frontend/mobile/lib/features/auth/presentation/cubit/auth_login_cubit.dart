import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/errors/auth_notice_type.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_login_state.dart';

class AuthLoginCubit extends Cubit<AuthLoginState> {
  final LoginRepository repository;
  final TokenStorage tokenStorage;

  AuthLoginCubit({required this.repository, required this.tokenStorage})
    : super(const AuthLoginState());

  Future<void> login({required String email, required String password}) async {
    emit(const AuthLoginState(status: AuthLoginStatus.loading));

    try {
      final request = LoginRequestModel(
        email: email.trim(),
        password: password,
      );

      final response = await repository.login(request);

      await tokenStorage.saveAccessToken(response.accessToken);

      emit(
        AuthLoginState(
          status: AuthLoginStatus.success,
          loginResponse: response,
        ),
      );
    } on DioException catch (error) {
      _handleDioError(error);
    } catch (_) {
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

  void _handleDioError(DioException error) {
    final responseData = error.response?.data;

    if (responseData is! Map) {
      emit(
        const AuthLoginState(
          status: AuthLoginStatus.failure,
          banner: AuthBannerContent(
            title: 'Connection Error',
            message: 'Unable to connect to the server. Please try again.',
            type: AuthNoticeType.error,
          ),
        ),
      );
      return;
    }

    final data = Map<String, dynamic>.from(responseData);
    final code = data['code']?.toString();
    final detail = data['detail']?.toString();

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

  void reset() {
    emit(const AuthLoginState());
  }
}
