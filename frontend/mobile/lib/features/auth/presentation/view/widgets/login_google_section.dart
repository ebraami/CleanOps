import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_divider.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/google_citizens_caption.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/google_sign_in_button.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class LoginGoogleSection extends StatelessWidget {
  const LoginGoogleSection({
    required this.isLoading,
    required this.onGoogleSignIn,
    this.isGoogleLoading = false,
    super.key,
  });

  final bool isLoading;
  final VoidCallback onGoogleSignIn;
  final bool isGoogleLoading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthDivider(label: l10n.orContinueWith),
        SizedBox(height: context.gap(16)),
        GoogleSignInButton(
          label: isGoogleLoading ? 'Connecting...' : l10n.continueWithGoogle,
          isLoading: isGoogleLoading,
          onPressed: isLoading || isGoogleLoading ? null : onGoogleSignIn,
        ),
        SizedBox(height: context.gap(8)),
        const GoogleCitizensCaption(),
      ],
    );
  }
}
