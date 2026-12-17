import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AuthSignupPrompt extends StatelessWidget {
  const AuthSignupPrompt({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          "Don't have an account? ",
          style: TextStyle(color: AppColors.authMuted, fontSize: 14),
        ),
        GestureDetector(
          onTap: onTap,
          child: const Text(
            'Sign Up →',
            style: TextStyle(
              color: AppColors.orange,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    ),
  );
}
