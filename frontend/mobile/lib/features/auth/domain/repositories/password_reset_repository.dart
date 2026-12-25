class PasswordResetException implements Exception {
  const PasswordResetException({
    required this.message,
    this.code,
    this.statusCode,
  });

  final String message;
  final String? code;
  final int? statusCode;

  bool get isRateLimited =>
      statusCode == 429 || code == 'RATE_LIMIT_EXCEEDED';

  bool get isInvalidCode => code == 'INVALID_RESET_CODE';

  @override
  String toString() => message;
}

abstract class PasswordResetRepository {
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
