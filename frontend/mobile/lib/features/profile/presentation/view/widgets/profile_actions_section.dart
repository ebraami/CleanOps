import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_delete_button.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ProfileActionsSection extends StatelessWidget {
  const ProfileActionsSection({
    required this.canSave,
    required this.isSaving,
    required this.isDeleting,
    required this.canDeleteAccount,
    required this.onSave,
    required this.onLogout,
    required this.onDeleteTap,
    super.key,
  });

  final bool canSave;
  final bool isSaving;
  final bool isDeleting;
  final bool canDeleteAccount;
  final VoidCallback onSave;
  final VoidCallback onLogout;
  final VoidCallback onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = isSaving || isDeleting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: l10n.saveChanges,
          isLoading: isSaving,
          loadingLabel: 'Saving…',
          loadingIndicator: SvgPicture.asset(
            'assets/images/figma/profile_loading_spinner.svg',
            width: 20,
            height: 20,
          ),
          onPressed: !canSave || busy ? null : onSave,
        ),
        SizedBox(height: context.gap(12)),
        SecondaryButton(label: l10n.logOut, onPressed: busy ? null : onLogout),
        if (canDeleteAccount) ...[
          SizedBox(height: context.gap(14)),
          Center(
            child: ProfileDeleteButton(
              label: l10n.deleteMyAccount,
              onPressed: busy ? null : onDeleteTap,
            ),
          ),
        ],
      ],
    );
  }
}
