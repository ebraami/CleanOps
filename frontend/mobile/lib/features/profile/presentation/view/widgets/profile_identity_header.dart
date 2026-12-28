import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({
    required this.fullName,
    required this.role,
    required this.accountStatus,
    super.key,
  });

  final String fullName;
  final String role;
  final String accountStatus;

  StatusBadgeTone get _statusTone => switch (accountStatus) {
    'ACTIVE' => StatusBadgeTone.green,
    'PENDING_APPROVAL' => StatusBadgeTone.amber,
    'SUSPENDED' || 'REJECTED' || 'DELETED' => StatusBadgeTone.red,
    _ => StatusBadgeTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ProfileAvatar(fullName: fullName),
        SizedBox(width: context.gap(16)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusBadge(
                    label: ProfileDisplayData.formatRole(role),
                    tone: StatusBadgeTone.orange,
                    preserveLabel: true,
                  ),
                  StatusBadge(
                    label: ProfileDisplayData.formatStatus(accountStatus),
                    tone: _statusTone,
                    preserveLabel: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
