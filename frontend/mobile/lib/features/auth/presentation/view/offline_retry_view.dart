import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OfflineRetryView extends StatelessWidget {
  const OfflineRetryView({this.onRetry, super.key});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AuthGradientShell(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: AppColors.sky,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 42,
                color: AppColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'No Internet Connection',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'We could not reach CleanOps servers to restore your session. Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Try Again',
            onPressed: onRetry ?? () => context.go(AppRouter.kSplashView),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Go to Log In',
            onPressed: () => context.go(AppRouter.kLoginView),
          ),
        ],
      ),
    );
  }
}
