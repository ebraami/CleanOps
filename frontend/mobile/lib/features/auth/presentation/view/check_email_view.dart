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
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CheckEmailView extends StatefulWidget {
  const CheckEmailView({required this.args, super.key});

  final PasswordResetArgs args;

  @override
  State<CheckEmailView> createState() => _CheckEmailViewState();
}

class _CheckEmailViewState extends State<CheckEmailView> {
  bool _resent = false;

  String _formatCountdown(int seconds) {
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final email = state.email.isNotEmpty ? state.email : widget.args.email;
        final info = _resent
            ? 'New code sent. Check your inbox and spam folder.'
            : (state.infoMessage ?? widget.args.serverMessage);

        return AuthGradientShell(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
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
                  SizedBox(height: context.gap(18)),
                  Center(
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: const BoxDecoration(
                        color: AppColors.orangeBadgeFill,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mark_email_unread_outlined,
                        size: 40,
                        color: AppColors.orange,
                      ),
                    ),
                  ),
                  SizedBox(height: context.gap(20)),
                  AuthPageHeading(
                    title: 'Check Your Email',
                    subtitle: email.isEmpty
                        ? 'If an eligible account exists, a 6-digit verification code has been requested. Codes expire in 10 minutes.'
                        : 'If an eligible account exists for $email, a 6-digit code has been requested. It expires in 10 minutes.',
                    compact: true,
                  ),
                  if (info != null && info.isNotEmpty) ...[
                    SizedBox(height: context.gap(16)),
                    PasswordResetNoticeBanner(
                      message: info,
                      isInfo: !_resent,
                      isSuccess: _resent,
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    SizedBox(height: context.gap(12)),
                    PasswordResetNoticeBanner(
                      message: state.errorMessage!,
                      isWarning: state.isRateLimited,
                    ),
                  ],
                  SizedBox(height: context.gap(26)),
                  PrimaryButton(
                    label: 'Enter 6-Digit Code',
                    onPressed: state.isLoading
                        ? null
                        : () => context.push(
                            '/auth/reset-password/verify-code',
                            extra: PasswordResetArgs(email: email),
                          ),
                  ),
                  SizedBox(height: context.gap(14)),
                  TextButton(
                    onPressed: state.canResend && email.isNotEmpty
                        ? () async {
                            final ok = await context
                                .read<PasswordResetCubit>()
                                .requestResetCode(email);
                            if (mounted && ok) {
                              setState(() => _resent = true);
                            }
                          }
                        : null,
                    child: Text(
                      state.resendCooldownSeconds > 0
                          ? 'Resend code in ${_formatCountdown(state.resendCooldownSeconds)}'
                          : 'Resend verification code',
                      style: AppTextStyles.secondaryButton.copyWith(
                        fontSize: 14,
                        color: state.canResend
                            ? AppColors.orange
                            : AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 12),
                child: TextButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/auth/forgot-password', extra: email),
                  child: const Text(
                    'Use a different email',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
