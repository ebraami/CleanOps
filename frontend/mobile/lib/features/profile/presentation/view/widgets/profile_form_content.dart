import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_actions_section.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_bottom_navigation_bar.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_edit_section.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_identity_header.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_readonly_card.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_section_label.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class ProfileFormContent extends StatelessWidget {
  const ProfileFormContent({required this.formKey, required this.user, required this.nameController, required this.phoneController, required this.hasEdits, required this.onFormChanged, required this.onSave, required this.onLogout, required this.onDeleteTap, this.isSaving = false, this.isDeleting = false, this.errorMessage, super.key});
  final GlobalKey<FormState> formKey;
  final ProfileDisplayData user;
  final TextEditingController nameController, phoneController;
  final bool hasEdits;
  final VoidCallback onFormChanged, onSave, onLogout, onDeleteTap;
  final bool isSaving, isDeleting;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthGradientShell(
      bottomNavigationBar: user.role == 'CITIZEN' ? const ProfileBottomNavigationBar() : null,
      child: Form(
        key: formKey,
        onChanged: onFormChanged,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: context.gap(12)),
          Row(
            children: [
              if (user.role != 'CITIZEN' && Navigator.of(context).canPop())
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
              Expanded(
                child: Text(
                  l10n.profileTitle,
                  style: AppTextStyles.screenTitle.copyWith(height: 1.2),
                ),
              ),
            ],
          ),
          SizedBox(height: context.gap(25)),
          ProfileIdentityHeader(fullName: user.fullName, role: user.role, accountStatus: user.accountStatus),
          SizedBox(height: context.gap(22)),
          ProfileEditSection(
            nameController: nameController,
            phoneController: phoneController,
            enabled: !isSaving && !isDeleting,
          ),
          SizedBox(height: context.gap(18)),
          ProfileSectionLabel(l10n.accountInfoSection),
          SizedBox(height: context.gap(8)),
          ProfileReadonlyCard(user: user),
          if (errorMessage != null) ...[
            SizedBox(height: context.gap(14)),
            ErrorBanner(title: 'Update failed', message: errorMessage!),
          ],
          SizedBox(height: context.gap(16)),
          ProfileActionsSection(
            canSave: hasEdits, isSaving: isSaving, isDeleting: isDeleting,
            canDeleteAccount: user.role == 'CITIZEN', onSave: onSave,
            onLogout: onLogout, onDeleteTap: onDeleteTap,
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}