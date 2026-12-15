import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({required this.password, super.key});

  final String password;

  int get _activeSegments {
    if (password.isEmpty) return 0;
    final checks = [
      password.length >= 8,
      RegExp(r'[A-Z]').hasMatch(password),
      RegExp(r'[a-z]').hasMatch(password) &&
          RegExp(r'[0-9]').hasMatch(password),
      RegExp(r'[^A-Za-z0-9]').hasMatch(password) && password.length >= 10,
    ].where((passed) => passed).length;
    return checks.clamp(1, 4);
  }

  (Color color, String label) get _feedback {
    if (password.isEmpty) {
      return (AppColors.helperMuted, 'Use 8–128 characters');
    }
    return switch (_activeSegments) {
      <= 1 => (AppColors.error, 'Password strength: Weak'),
      <= 3 => (AppColors.amberStroke, 'Password strength: Fair'),
      _ => (AppColors.success, 'Password strength: Strong'),
    };
  }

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
