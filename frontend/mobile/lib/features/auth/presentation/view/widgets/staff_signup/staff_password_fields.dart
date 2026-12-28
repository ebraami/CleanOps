import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_strength_meter.dart';
import 'package:flutter/material.dart';

class StaffPasswordFields extends StatelessWidget {
  const StaffPasswordFields({
    required this.passwordController,
    required this.confirmPasswordController,
    this.confirmFieldKey,
    this.enabled = true,
    super.key,
  });

  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final GlobalKey<FormFieldState<String>>? confirmFieldKey;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CREATE PASSWORD',
          style: TextStyle(
            color: enabled
                ? AppColors.navy
                : AppColors.textSecondary.withValues(alpha: 0.45),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),

        CleanOpsInput(
          hint: 'Password',
          iconAsset: 'assets/images/figma/icon_lock.svg',
          controller: passwordController,
          isPassword: true,
          maxLength: 128,
          validator: Validators.password,
          onChanged: (_) {
            if (confirmPasswordController.text.isNotEmpty) {
              confirmFieldKey?.currentState?.validate();
            }
          },
          textInputAction: TextInputAction.next,
          enabled: enabled,
        ),

        const SizedBox(height: 8),

        ValueListenableBuilder<TextEditingValue>(
          valueListenable: passwordController,
          builder: (_, value, _) =>
              PasswordStrengthMeter(password: value.text),
        ),

        const SizedBox(height: 13),

        CleanOpsInput(
          hint: 'Confirm password',
          iconAsset: 'assets/images/figma/icon_lock.svg',
          controller: confirmPasswordController,
          fieldKey: confirmFieldKey,
          isPassword: true,
          maxLength: 128,
          validator: (value) =>
              Validators.matchesPassword(value, passwordController.text),
          textInputAction: TextInputAction.done,
          enabled: enabled,
        ),
      ],
    );
  }
}
