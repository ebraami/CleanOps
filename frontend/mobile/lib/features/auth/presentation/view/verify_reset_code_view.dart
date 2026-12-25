import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_state.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_reset_notice_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class VerifyResetCodeView extends StatefulWidget {
  const VerifyResetCodeView({required this.args, super.key});

  final PasswordResetArgs args;

  @override
  State<VerifyResetCodeView> createState() => _VerifyResetCodeViewState();
}

class _VerifyResetCodeViewState extends State<VerifyResetCodeView> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify(String email) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final token = await context.read<PasswordResetCubit>().verifyCode(
      email: email,
      code: _codeController.text,
    );
    if (!mounted || token == null) return;

    context.push(
      '/auth/reset-password',
      extra: PasswordResetArgs(email: email, resetToken: token),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final email = state.email.isNotEmpty ? state.email : widget.args.email;

        return AuthGradientShell(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: AuthBackButton(
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go('/auth/forgot-password', extra: email),
                  ),
                ),
                SizedBox(height: context.gap(16)),
                Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.sky,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.pin_outlined,
                      size: 34,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                SizedBox(height: context.gap(20)),
                AuthPageHeading(
                  title: 'Verify Reset Code',
                  subtitle: email.isEmpty
                      ? 'Enter the 6-digit code sent to your email.'
                      : 'Enter the 6-digit code sent to $email.',
                  compact: true,
                ),
                if (state.errorMessage != null) ...[
                  SizedBox(height: context.gap(16)),
                  PasswordResetNoticeBanner(
                    message: state.errorMessage!,
                    isWarning: state.isRateLimited,
                  ),
                ] else if (state.infoMessage != null &&
                    state.infoMessage!.isNotEmpty) ...[
                  SizedBox(height: context.gap(16)),
                  PasswordResetNoticeBanner(
                    message: state.infoMessage!,
                    isInfo: true,
                  ),
                ],
                SizedBox(height: context.gap(26)),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.shadow,
                        blurRadius: 6,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextFormField(
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: const TextStyle(
                      color: AppColors.navyDeep,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 12,
                    ),
                    validator: (value) {
                      final code = value?.trim() ?? '';
                      if (code.length != 6) {
                        return 'Please enter all 6 digits.';
                      }
                      return null;
                    },
                    onChanged: (_) =>
                        context.read<PasswordResetCubit>().clearMessages(),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '000000',
                      hintStyle: TextStyle(
                        color: AppColors.muted.withValues(alpha: 0.4),
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 12,
                      ),
                      filled: true,
                      fillColor: AppColors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 18,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide(
                          color: state.isInvalidCode
                              ? AppColors.error
                              : AppColors.border,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: const BorderSide(
                          color: AppColors.orange,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: context.gap(24)),
                PrimaryButton(
                  label: 'Verify Code',
                  loadingLabel: 'Verifying...',
                  isLoading: state.isLoading,
                  onPressed: state.isLoading ? null : () => _verify(email),
                ),
                SizedBox(height: context.gap(14)),
                TextButton(
                  onPressed: state.canResend && email.isNotEmpty
                      ? () => context
                            .read<PasswordResetCubit>()
                            .requestResetCode(email)
                      : null,
                  child: Text(
                    state.resendCooldownSeconds > 0
                        ? 'Resend code in ${state.resendCooldownSeconds}s'
                        : 'Resend code',
                    style: AppTextStyles.secondaryButton.copyWith(
                      fontSize: 14,
                      color: state.canResend ? AppColors.orange : AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
