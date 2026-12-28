
import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

enum InviteCodeStatus {
  idle,
  checking,
  valid,
  invalid,
  capacityFull,
  rateLimited,
  unavailable,
}

class InviteCodeStatusView extends StatelessWidget {
  const InviteCodeStatusView({
    required this.status,
    this.message,
    this.companyName,
    this.remainingOpsManagers,
    this.remainingTeamMembers,
    super.key,
  });

  final InviteCodeStatus status;
  final String? message;
  final String? companyName;
  final int? remainingOpsManagers;
  final int? remainingTeamMembers;

  @override
  Widget build(BuildContext context) {
    if (status == InviteCodeStatus.idle) {
      return const SizedBox.shrink();
    }

    late final Color color;
    late final IconData icon;
    late final String text;

    switch (status) {
      case InviteCodeStatus.checking:
        color = AppColors.textSecondary;
        icon = Icons.hourglass_top_rounded;
        text = 'Checking invite code...';
        break;

      case InviteCodeStatus.valid:
        color = AppColors.success;
        icon = Icons.check_circle_outline;
        final parts = <String>[];
        if (companyName != null && companyName!.trim().isNotEmpty) {
          parts.add(companyName!.trim());
        } else {
          parts.add('Invite code is valid');
        }
        if (remainingOpsManagers != null || remainingTeamMembers != null) {
          parts.add(
            'Ops slots: ${remainingOpsManagers ?? '—'} · Team slots: ${remainingTeamMembers ?? '—'}',
          );
        }
        text = parts.join(' — ');
        break;

      case InviteCodeStatus.invalid:
        color = AppColors.error;
        icon = Icons.error_outline;
        text = message ?? 'Invalid invite code';
        break;

      case InviteCodeStatus.capacityFull:
        color = AppColors.amberTitle;
        icon = Icons.warning_amber_rounded;
        text = message ?? 'Company role capacity is full';
        break;

      case InviteCodeStatus.rateLimited:
        color = AppColors.error;
        icon = Icons.timer_outlined;
        text = message ?? 'Too many attempts. Try again later.';
        break;

      case InviteCodeStatus.unavailable:
        color = AppColors.error;
        icon = Icons.cloud_off_outlined;
        text = message ?? 'Invite validation is currently unavailable';
        break;

      case InviteCodeStatus.idle:
        return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (status == InviteCodeStatus.checking)
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          else
            Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
