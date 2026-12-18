import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty and out-of-range passwords are weak or neutral', () {
    expect(PasswordStrengthEvaluator.evaluate(''), PasswordStrength.empty);
    expect(
      PasswordStrengthEvaluator.evaluate('1234567'),
      PasswordStrength.weak,
    );
    expect(
      PasswordStrengthEvaluator.evaluate(List.filled(129, 'a').join()),
      PasswordStrength.weak,
    );
  });

  test('valid passwords are not labeled weak only for lacking symbols', () {
    expect(
      PasswordStrengthEvaluator.evaluate('12345678'),
      PasswordStrength.fair,
    );
    expect(
      PasswordStrengthEvaluator.evaluate('abcdefgh'),
      PasswordStrength.fair,
    );
  });

  test('long passwords with mixed character groups are strong', () {
    expect(
      PasswordStrengthEvaluator.evaluate('CleanOps#2026'),
      PasswordStrength.strong,
    );
  });
}
