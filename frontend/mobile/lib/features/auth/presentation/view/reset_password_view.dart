import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_state.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_form_field.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_reset_notice_banner.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_strength_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class ResetPasswordView extends StatefulWidget {
  const ResetPasswordView({required this.args, super.key});

  final PasswordResetArgs args;

  @override
  State<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<ResetPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _confirmFieldKey = GlobalKey<FormFieldState<String>>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit(String? resetToken) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (resetToken == null || resetToken.trim().isEmpty) {
      context.go(
        '/auth/forgot-password',
        extra: widget.args.email,
      );
      return;
    }

    final ok = await context.read<PasswordResetCubit>().resetPassword(
      resetToken: resetToken,
      newPassword: _passwordController.text,
    );
    if (!mounted || !ok) return;

    context.go('/auth/reset-password/success');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final resetToken = state.resetToken ?? widget.args.resetToken;
        final pw = _passwordController.text;
        final confirm = _confirmController.text;
        final passwordsMatch = pw.isNotEmpty && confirm.isNotEmpty && pw == confirm;
        final canSubmit =
            !state.isLoading &&
            Validators.password(pw) == null &&
            passwordsMatch;

        return AuthGradientShell(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: AuthBackButton(
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/login'),
                  ),
                ),
                SizedBox(height: context.gap(14)),
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      color: AppColors.sky,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 40,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                SizedBox(height: context.gap(18)),
                const AuthPageHeading(
                  title: 'Set New Password',
                  subtitle:
                      'Create a strong password (8 characters up to 72 bytes) for your CleanOps account.',
                  compact: true,
                ),
                if (state.errorMessage != null) ...[
                  SizedBox(height: context.gap(16)),
                  PasswordResetNoticeBanner(
                    message: state.errorMessage!,
                    isWarning: state.isRateLimited,
                  ),
                ],
                SizedBox(height: context.gap(24)),
                AuthFormField(
                  hint: 'New password',
                  iconAsset: 'icon_lock.svg',
                  controller: _passwordController,
                  isPassword: true,
                  maxLength: 72,
                  validator: Validators.password,
                  onChanged: (_) {
                    context.read<PasswordResetCubit>().clearMessages();
                    if (_confirmController.text.isNotEmpty) {
                      _confirmFieldKey.currentState?.validate();
                    }
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                PasswordStrengthMeter(password: pw),
                SizedBox(height: context.gap(16)),
                AuthFormField(
                  hint: 'Confirm new password',
                  iconAsset: 'icon_lock.svg',
                  controller: _confirmController,
                  fieldKey: _confirmFieldKey,
                  isPassword: true,
                  maxLength: 72,
                  validator: (value) =>
                      Validators.matchesPassword(value, _passwordController.text),
                  onChanged: (_) {
                    context.read<PasswordResetCubit>().clearMessages();
                    setState(() {});
                  },
                ),
                if (confirm.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        passwordsMatch
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        size: 16,
                        color: passwordsMatch
                            ? AppColors.success
                            : AppColors.error,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        passwordsMatch
                            ? 'Passwords match'
                            : "Passwords don't match",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: passwordsMatch
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: context.gap(26)),
                PrimaryButton(
                  label: 'Update Password',
                  loadingLabel: 'Updating...',
                  isLoading: state.isLoading,
                  onPressed: canSubmit ? () => _submit(resetToken) : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
