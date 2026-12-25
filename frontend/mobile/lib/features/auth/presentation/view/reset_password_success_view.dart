import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ResetPasswordSuccessView extends StatelessWidget {
  const ResetPasswordSuccessView({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthGradientShell(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.successFill,
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Icon(
                Icons.check_circle_outline_rounded,
                size: 46,
                color: AppColors.success,
              ),
            ),
          ),
          SizedBox(height: context.gap(24)),
          const AuthPageHeading(
            title: 'Password Updated',
            subtitle:
                'Your CleanOps password has been changed. Sign in with your new password to continue.',
            compact: true,
          ),
          SizedBox(height: context.gap(32)),
          PrimaryButton(
            label: 'Back to Sign In',
            onPressed: () => context.go('/login'),
          ),
        ],
      ),
    );
  }
}
