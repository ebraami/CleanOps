enum PasswordStrength { empty, weak, fair, strong }

abstract final class PasswordStrengthEvaluator {
  static PasswordStrength evaluate(String password) {
    if (password.isEmpty) return PasswordStrength.empty;
    if (password.length < 8 || password.length > 128) {
      return PasswordStrength.weak;
    }

    final characterGroups = [
      RegExp(r'[A-Z]').hasMatch(password),
      RegExp(r'[a-z]').hasMatch(password),
      RegExp(r'[0-9]').hasMatch(password),
      RegExp(r'[^A-Za-z0-9]').hasMatch(password),
    ].where((matches) => matches).length;

    if (password.length >= 12 && characterGroups >= 3) {
      return PasswordStrength.strong;
    }
    return PasswordStrength.fair;
  }
}
