import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/clean_ops_input.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_section_label.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ProfileEditSection extends StatelessWidget {
  const ProfileEditSection({
    required this.nameController,
    required this.phoneController,
    this.enabled = true,
    super.key,
  });

  final TextEditingController nameController;
  final TextEditingController phoneController;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSectionLabel(l10n.editProfileSection),
        SizedBox(height: context.gap(10)),
        CleanOpsInput(
          hint: 'Full Name',
          iconAsset: 'assets/images/figma/icon_person.svg',
          controller: nameController,
          enabled: enabled,
          maxLength: 150,
          validator: Validators.fullName,
        ),
        SizedBox(height: context.gap(10)),
        CleanOpsInput(
          hint: 'Phone (optional)',
          iconAsset: 'assets/images/figma/icon_phone.svg',
          controller: phoneController,
          enabled: enabled,
          maxLength: 30,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          validator: Validators.profileOptionalPhone,
        ),
      ],
    );
  }
}
