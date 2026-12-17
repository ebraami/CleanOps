import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_screen_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/approval_progress_card.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/pending_approval_illustration.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class PendingApprovalView extends StatelessWidget {
  const PendingApprovalView({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return AuthScreenShell(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: (width * .055).clamp(20, 42).toDouble()),
              const PendingApprovalIllustration(),
              SizedBox(height: (width * .075).clamp(24, 34).toDouble()),
              const Text(
                'Application Pending\nApproval',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 22,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'We have received your application. Our team will review it and you will be able to log in once it is approved.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.authMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              const ApprovalProgressCard(),
              const SizedBox(height: 38),
              AuthPrimaryButton(
                label: 'Back to Login',
                onPressed: () => context.go(AppRouter.kLoginPendingView),
              ),
              SizedBox(height: (width * .04).clamp(16, 28).toDouble()),
            ],
          ),
        ),
      ),
    );
  }
}
