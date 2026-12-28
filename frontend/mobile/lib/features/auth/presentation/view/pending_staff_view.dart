import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_screen_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/pending_approval_illustration.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class PendingStaffView extends StatefulWidget {
  const PendingStaffView({
    this.onCheckStatus,
    this.onLogout,
    super.key,
  });

  /// Returns `true` when approved/active, `false` when still pending.
  final Future<bool> Function()? onCheckStatus;
  final VoidCallback? onLogout;

  @override
  State<PendingStaffView> createState() => _PendingStaffViewState();
}

class _PendingStaffViewState extends State<PendingStaffView> {
  bool _isChecking = false;

  Future<void> _handleCheckStatus() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    try {
      final isActive =
          widget.onCheckStatus != null ? await widget.onCheckStatus!() : false;
      if (!mounted) return;
      if (!isActive) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Still awaiting approval. Check again later.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not check approval status. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  void _handleLogout() {
    if (widget.onLogout != null) {
      widget.onLogout!();
    } else {
      context.go(AppRouter.kLoginView);
    }
  }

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
              SizedBox(height: (width * .06).clamp(24, 48).toDouble()),
              const PendingApprovalIllustration(),
              SizedBox(height: (width * .07).clamp(22, 34).toDouble()),
              const Text(
                'Awaiting Company\nManager Approval',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 22,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your staff account request was received. Once your Company Manager approves it, you can enter your workspace.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.authMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 32),
              AuthPrimaryButton(
                label: 'Check Status',
                isLoading: _isChecking,
                onPressed: _isChecking ? null : _handleCheckStatus,
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: _handleLogout,
                child: const Text(
                  'Log Out',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(height: (width * .04).clamp(16, 28).toDouble()),
            ],
          ),
        ),
      ),
    );
  }
}
