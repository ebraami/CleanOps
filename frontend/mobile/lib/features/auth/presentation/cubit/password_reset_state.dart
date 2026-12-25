enum PasswordResetStatus {
  initial,
  loading,
  codeSent,
  codeVerified,
  success,
  failure,
}

class PasswordResetState {
  const PasswordResetState({
    this.status = PasswordResetStatus.initial,
    this.email = '',
    this.resetToken,
    this.infoMessage,
    this.errorMessage,
    this.isRateLimited = false,
    this.isInvalidCode = false,
    this.resendCooldownSeconds = 0,
  });

  final PasswordResetStatus status;
  final String email;
  final String? resetToken;
  final String? infoMessage;
  final String? errorMessage;
  final bool isRateLimited;
  final bool isInvalidCode;
  final int resendCooldownSeconds;

  bool get isLoading => status == PasswordResetStatus.loading;
  bool get canResend => !isLoading && resendCooldownSeconds <= 0;

  PasswordResetState copyWith({
    PasswordResetStatus? status,
    String? email,
    String? resetToken,
    String? infoMessage,
    String? errorMessage,
    bool? isRateLimited,
    bool? isInvalidCode,
    int? resendCooldownSeconds,
    bool clearError = false,
    bool clearInfo = false,
    bool clearResetToken = false,
  }) => PasswordResetState(
    status: status ?? this.status,
    email: email ?? this.email,
    resetToken: clearResetToken ? null : (resetToken ?? this.resetToken),
    infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    isRateLimited: clearError ? false : (isRateLimited ?? this.isRateLimited),
    isInvalidCode: clearError ? false : (isInvalidCode ?? this.isInvalidCode),
    resendCooldownSeconds:
        resendCooldownSeconds ?? this.resendCooldownSeconds,
  );
}
