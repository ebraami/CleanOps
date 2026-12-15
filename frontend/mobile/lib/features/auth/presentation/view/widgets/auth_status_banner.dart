import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_status_icon.dart';
import 'package:flutter/material.dart';

class AuthStatusBanner extends StatelessWidget {
  const AuthStatusBanner({required this.notice, this.onTap, super.key});

  final LoginNotice notice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pending = notice == LoginNotice.pending;
    final title = switch (notice) {
      LoginNotice.pending => 'Account Pending Approval',
      LoginNotice.rejected => 'Application Rejected',
      LoginNotice.suspended => 'Account Suspended',
      LoginNotice.restricted => 'Account Access Restricted',
    };
    final message = switch (notice) {
      LoginNotice.pending =>
        'Your application is still under review. You can sign in once it is approved.',
      LoginNotice.rejected =>
        'Your application was rejected. Contact CleanOps support for help.',
      LoginNotice.suspended =>
        'This account is suspended. Contact CleanOps support for help.',
      LoginNotice.restricted =>
        'This account cannot access the application. Contact support.',
    };
    final background = pending
        ? const Color(0xFFFFF4DF)
        : const Color(0xFFFDEBEC);
    final border = pending ? const Color(0xFFFFB547) : const Color(0xFFFF6262);
    final titleColor = pending
        ? const Color(0xFF8A5500)
        : const Color(0xFF9A2222);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              AuthStatusIcon(pending: pending),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 11,
                        height: 1.28,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
