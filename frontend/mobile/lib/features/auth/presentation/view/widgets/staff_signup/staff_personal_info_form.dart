import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';
import 'package:flutter/material.dart';

class StaffPersonalInfoForm extends StatelessWidget {
  const StaffPersonalInfoForm({
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    this.enabled = true,
    super.key,
  });

  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: 'PERSONAL INFORMATION', enabled: enabled),
        const SizedBox(height: 12),

        CleanOpsInput(
          hint: 'Full name',
          iconAsset: 'assets/images/figma/icon_person.svg',
          controller: nameController,
          maxLength: 150,
          validator: Validators.fullName,
          textInputAction: TextInputAction.next,
          enabled: enabled,
        ),

        const SizedBox(height: 13),

        CleanOpsInput(
          hint: 'Email address',
          iconAsset: 'assets/images/figma/icon_mail.svg',
          controller: emailController,
          maxLength: 255,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
          textInputAction: TextInputAction.next,
          enabled: enabled,
        ),

        const SizedBox(height: 13),

        CleanOpsInput(
          hint: 'Phone number (optional)',
          iconAsset: 'assets/images/figma/icon_phone.svg',
          controller: phoneController,
          maxLength: 30,
          keyboardType: TextInputType.phone,
          validator: Validators.optionalPhone,
          textInputAction: TextInputAction.next,
          enabled: enabled,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.enabled});

  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        color: enabled
            ? AppColors.navy
            : AppColors.textSecondary.withValues(alpha: 0.45),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }
}
