import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_readonly_row.dart';
import 'package:flutter/material.dart';

class ProfileReadonlyCard extends StatelessWidget {
  const ProfileReadonlyCard({required this.user, super.key});
  final ProfileDisplayData user;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 172),
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: ProfileReadonlyRow(label: 'Email', value: user.email, showLock: true),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: ProfileReadonlyRow(label: 'Role', value: ProfileDisplayData.formatRole(user.role)),
        ),
        if (user.companyName != null && user.companyName!.trim().isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: ProfileReadonlyRow(label: 'Company', value: user.companyName!.trim()),
          ),
        if (user.teamName != null && user.teamName!.trim().isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: ProfileReadonlyRow(label: 'Team', value: user.teamName!.trim()),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: ProfileReadonlyRow(
            label: 'Account status',
            value: ProfileDisplayData.formatStatus(user.accountStatus),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: ProfileReadonlyRow(
            label: 'Sign-in method',
            value: ProfileDisplayData.formatProvider(user.authProvider),
          ),
        ),
      ],
    ),
  );
}