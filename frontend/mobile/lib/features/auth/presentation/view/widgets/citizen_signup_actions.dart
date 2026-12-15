import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_divider.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/google_sign_in_button.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class CitizenSignupActions extends StatelessWidget {
  const CitizenSignupActions({
    required this.isEnabled,
    required this.isLoading,
    required this.onSubmit,
    required this.onGoogleSignup,
    super.key,
  });

  final bool isEnabled;
  final bool isLoading;
  final VoidCallback onSubmit;
  final VoidCallback onGoogleSignup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: l10n.createAccountButton,
          isLoading: isLoading,
          onPressed: !isEnabled || isLoading ? null : onSubmit,
        ),
        SizedBox(height: context.gap(20)),
        AuthDivider(label: l10n.orDivider),
        SizedBox(height: context.gap(14)),
        GoogleSignInButton(
          label: l10n.signUpWithGoogle,
          onPressed: isLoading ? null : onGoogleSignup,
        ),
      ],
    );
  }
}
