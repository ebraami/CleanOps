import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_field.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class LoginFormSection extends StatelessWidget {
  const LoginFormSection({
    required this.emailController,
    required this.passwordController,
    required this.isLoading,
    required this.isRateLimited,
    required this.onSubmit,
    this.isInteractionDisabled = false,
    this.onFieldChanged,
    this.fieldErrors = const {},
    super.key,
  });
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool isLoading;
  final bool isRateLimited;
  final bool isInteractionDisabled;
  final VoidCallback onSubmit;
  final ValueChanged<String>? onFieldChanged;
  final Map<String, String> fieldErrors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final disabled = isLoading || isRateLimited || isInteractionDisabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LoginField(
          hint: 'Email',
          iconAsset: 'assets/images/figma/icon_mail.svg',
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
          errorText: fieldErrors['email'],
          onChanged: (_) => onFieldChanged?.call('email'),
        ),
        SizedBox(height: context.gap(10)),
        LoginField(
          hint: 'Password',
          iconAsset: 'assets/images/figma/icon_lock.svg',
          controller: passwordController,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          isPassword: true,
          maxLength: 128,
          validator: Validators.password,
          errorText: fieldErrors['password'],
          onChanged: (_) => onFieldChanged?.call('password'),
        ),
        SizedBox(height: context.gap(22)),
        PrimaryButton(
          label: l10n.loginButton,
          loadingLabel: l10n.loggingIn,
          isLoading: isLoading,
          onPressed: disabled ? null : onSubmit,
        ),
      ],
    );
  }
}
