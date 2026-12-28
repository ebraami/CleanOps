import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/auth/presentation/logic/password_strength.dart';
import 'package:flutter/material.dart';

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({required this.password, super.key});

  final String password;

  int get _activeSegments =>
      switch (PasswordStrengthEvaluator.evaluate(password)) {
        PasswordStrength.empty => 0,
        PasswordStrength.weak => 1,
        PasswordStrength.fair => 2,
        PasswordStrength.strong => 4,
      };

  (Color color, String label)
  get _feedback => switch (PasswordStrengthEvaluator.evaluate(password)) {
    PasswordStrength.empty => (AppColors.helperMuted, 'Use 8–128 characters'),
    PasswordStrength.weak => (AppColors.error, 'Password strength: Weak'),
    PasswordStrength.fair => (AppColors.amberStroke, 'Password strength: Medium'),
    PasswordStrength.strong => (AppColors.success, 'Password strength: Strong'),
  };

  @override
  Widget build(BuildContext context) {
    final activeCount = _activeSegments;
    final (color, label) = _feedback;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (index) {
            final active = index < activeCount;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 3 ? 10 : 0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 4,
                  decoration: BoxDecoration(
                    color: active ? color : AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Text(label, style: AppTextStyles.helperMuted.copyWith(color: color)),
      ],
    );
  }
}
