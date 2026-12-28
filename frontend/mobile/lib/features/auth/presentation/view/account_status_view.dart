import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AccountStatusArgs {
  const AccountStatusArgs({
    required this.status,
    this.title,
    this.message,
    this.reason,
  });

  final String status;
  final String? title;
  final String? message;
  final String? reason;
}

class AccountStatusView extends StatelessWidget {
  const AccountStatusView({required this.args, super.key});

  final AccountStatusArgs args;

  @override
  Widget build(BuildContext context) {
    final normalized = args.status.toUpperCase();
    final (icon, iconColor, iconBg, defaultTitle, defaultMessage) =
        switch (normalized) {
          'SUSPENDED' => (
            Icons.block_rounded,
            AppColors.errorTitle,
            AppColors.errorFill,
            'Account Suspended',
            'Your account has been suspended. Contact CleanOps support for assistance.',
          ),
          'DELETED' => (
            Icons.person_off_outlined,
            AppColors.errorTitle,
            AppColors.errorFill,
            'Account Deleted',
            'This account is no longer active. You can create a new account or contact support.',
          ),
          'REJECTED' => (
            Icons.cancel_outlined,
            AppColors.errorTitle,
            AppColors.errorFill,
            'Application Rejected',
            'Your application was rejected. Review the reason below or contact support.',
          ),
          'WEB_ONLY' => (
            Icons.laptop_mac_rounded,
            AppColors.navy,
            AppColors.sky,
            'Web Portal Required',
            'Platform Administrator accounts are managed in the CleanOps web portal.',
          ),
          _ => (
            Icons.info_outline_rounded,
            AppColors.amberTitle,
            AppColors.amberFill,
            'Account Unavailable',
            'This account cannot access the mobile app right now.',
          ),
        };

    final reason = args.reason?.trim();

    return AuthGradientShell(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 42, color: iconColor),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            args.title ?? defaultTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            args.message ?? defaultMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          if (reason != null && reason.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.errorIconBg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REASON',
                    style: TextStyle(
                      color: AppColors.errorTitle,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    reason,
                    style: const TextStyle(
                      color: AppColors.errorTitle,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Back to Log In',
            onPressed: () => context.go(AppRouter.kLoginView),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Contact Support',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('CleanOps Support'),
                content: const Text(
                  'Please email support@cleanops.io with your registered email address for help restoring access.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
