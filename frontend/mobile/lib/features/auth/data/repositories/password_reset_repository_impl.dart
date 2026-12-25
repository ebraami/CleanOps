import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/features/auth/data/datasources/password_reset_remote_data_source.dart';
import 'package:clean_ops/features/auth/domain/repositories/password_reset_repository.dart';
import 'package:dio/dio.dart';

class PasswordResetRepositoryImpl implements PasswordResetRepository {
  PasswordResetRepositoryImpl({required this.remoteDataSource});

  final PasswordResetRemoteDataSource remoteDataSource;

  @override
  Future<String> requestResetCode(String email) async {
    try {
      return await remoteDataSource.requestResetCode(email);
    } on DioException catch (error) {
      throw _translateDioError(
        error,
        fallback: 'Could not send reset code. Please check your connection and try again.',
      );
    } catch (error) {
      if (error is PasswordResetException) rethrow;
      throw const PasswordResetException(
        message: 'Could not send reset code. Please try again.',
      );
    }
  }

  @override
  Future<String> verifyResetCode({
    required String email,
    required String code,
  }) async {
    try {
      return await remoteDataSource.verifyResetCode(email: email, code: code);
    } on DioException catch (error) {
      throw _translateDioError(
        error,
        fallback: 'Could not verify the 6-digit code. Please try again.',
      );
    } catch (error) {
      if (error is PasswordResetException) rethrow;
      throw const PasswordResetException(
        message: 'Could not verify the reset code. Please try again.',
      );
    }
  }

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      await remoteDataSource.resetPassword(
        resetToken: resetToken,
        newPassword: newPassword,
      );
    } on DioException catch (error) {
      throw _translateDioError(
        error,
        fallback: 'Could not update your password. Please try again.',
      );
    } catch (error) {
      if (error is PasswordResetException) rethrow;
      throw const PasswordResetException(
        message: 'Could not update your password. Please try again.',
      );
    }
  }

  PasswordResetException _translateDioError(
    DioException error, {
    required String fallback,
  }) {
    final problem = ProblemDetailParser.parse(error);
    final statusCode = problem?.statusCode ?? error.response?.statusCode;
    final code = problem?.code;

    if (statusCode == 429 || code == 'RATE_LIMIT_EXCEEDED') {
      return PasswordResetException(
        message: 'Too many requests. Please wait a minute and try again.',
        code: code ?? 'RATE_LIMIT_EXCEEDED',
        statusCode: 429,
      );
    }

    if (code == 'INVALID_RESET_CODE') {
      return PasswordResetException(
        message:
            problem?.detail?.trim().isNotEmpty == true
                ? problem!.detail!.trim()
                : 'Invalid or expired reset code. Please check the digits or request a new code.',
        code: code,
        statusCode: statusCode ?? 400,
      );
    }

    final detail = problem?.detail?.trim();
    if (detail != null && detail.isNotEmpty) {
      return PasswordResetException(
        message: detail,
        code: code,
        statusCode: statusCode,
      );
    }

    final title = problem?.title?.trim();
    return PasswordResetException(
      message: (title != null && title.isNotEmpty) ? title : fallback,
      code: code,
      statusCode: statusCode,
    );
  }
}
