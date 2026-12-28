import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class NotFoundView extends StatelessWidget {
  const NotFoundView({this.path, super.key});

  final String? path;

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
                color: AppColors.orangeBadgeFill,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.explore_off_outlined,
                size: 42,
                color: AppColors.orange,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Page Not Found',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            path == null || path!.isEmpty
                ? 'The requested screen could not be found.'
                : 'We could not find "$path".',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Back to Home',
            onPressed: () => context.go(AppRouter.kSplashView),
          ),
        ],
      ),
    );
  }
}
