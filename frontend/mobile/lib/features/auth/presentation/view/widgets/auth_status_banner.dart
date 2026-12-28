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
    final withdrawn = notice == LoginNotice.withdrawn;
    final sessionExpired = notice == LoginNotice.sessionExpired;
    final warning = pending || withdrawn || sessionExpired;
    final title = switch (notice) {
      LoginNotice.pending => 'Account Pending Approval',
      LoginNotice.withdrawn => 'Application Withdrawn',
      LoginNotice.rejected => 'Application Rejected',
      LoginNotice.suspended => 'Account Suspended',
      LoginNotice.restricted => 'Account Access Restricted',
      LoginNotice.sessionExpired => 'Session Expired',
    };
    final message = switch (notice) {
      LoginNotice.pending =>
        'Your application is still under review. You can sign in once it is approved.',
      LoginNotice.withdrawn => 'You withdrew your company application.',
      LoginNotice.rejected =>
        'Your application was rejected. Contact CleanOps support for help.',
      LoginNotice.suspended =>
        'This account is suspended. Contact CleanOps support for help.',
      LoginNotice.restricted =>
        'This account cannot access the application. Contact support.',
      LoginNotice.sessionExpired => 'Please sign in again to continue.',
    };
    final background = warning
        ? const Color(0xFFFFF4DF)
        : const Color(0xFFFDEBEC);
    final border = warning ? const Color(0xFFFFB547) : const Color(0xFFFF6262);
    final titleColor = warning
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
              AuthStatusIcon(pending: pending, warning: withdrawn),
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
