class PasswordResetArgs {
  const PasswordResetArgs({
    this.email = '',
    this.resetToken,
    this.serverMessage,
  });

  final String email;
  final String? resetToken;
  final String? serverMessage;

  PasswordResetArgs copyWith({
    String? email,
    String? resetToken,
    String? serverMessage,
  }) => PasswordResetArgs(
    email: email ?? this.email,
    resetToken: resetToken ?? this.resetToken,
    serverMessage: serverMessage ?? this.serverMessage,
  );
}
