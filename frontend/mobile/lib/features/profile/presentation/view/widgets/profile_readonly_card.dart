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
    height: 172,
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.border)),
    child: Column(children: [
      SizedBox(height: 38, child: ProfileReadonlyRow(label: 'Email', value: user.email, showLock: true)),
      SizedBox(height: 38, child: ProfileReadonlyRow(label: 'Role', value: user.role)),
      SizedBox(height: 38, child: ProfileReadonlyRow(label: 'Account status', value: user.accountStatus)),
      SizedBox(height: 38, child: ProfileReadonlyRow(label: 'Sign-in method', value: user.authProvider)),
    ]),
  );
}