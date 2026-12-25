import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';

abstract class PasswordResetRemoteDataSource {
  Future<String> requestResetCode(String email);

  Future<String> verifyResetCode({
    required String email,
    required String code,
  });

  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  });
}

class PasswordResetRemoteDataSourceImpl
    implements PasswordResetRemoteDataSource {
  PasswordResetRemoteDataSourceImpl({required this.apiConsumer});

  final ApiConsumer apiConsumer;

  @override
  Future<String> requestResetCode(String email) async {
    final response = await apiConsumer.post(
      ApiEndpoint.forgotPassword,
      data: {'email': email.trim()},
    );

    final data = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : const <String, dynamic>{};

    final message = data['message']?.toString().trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }

    return 'If an account matches that email address, we have sent a 6-digit verification code.';
  }

  @override
  Future<String> verifyResetCode({
    required String email,
    required String code,
  }) async {
    final response = await apiConsumer.post(
      ApiEndpoint.verifyResetCode,
      data: {'email': email.trim(), 'code': code.trim()},
    );

    final data = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : const <String, dynamic>{};

    final token = data['resetToken']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw StateError('Verification succeeded without a reset token.');
    }

    return token;
  }

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    await apiConsumer.post(
      ApiEndpoint.resetPassword,
      data: {'resetToken': resetToken, 'newPassword': newPassword},
    );
  }
}
