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

class CheckEmailView extends StatelessWidget {
  const CheckEmailView({required this.args, super.key});

  final PasswordResetArgs args;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final email = state.email.isNotEmpty ? state.email : args.email;
        final info = state.infoMessage ?? args.serverMessage;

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
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: AppColors.orangeBadgeFill,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.mark_email_unread_outlined,
                        size: 38,
                        color: AppColors.orange,
                      ),
                    ),
                  ),
                  SizedBox(height: context.gap(20)),
                  AuthPageHeading(
                    title: 'Check Your Email',
                    subtitle: email.isEmpty
                        ? 'Use the 6-digit verification code we sent to your inbox.'
                        : 'We sent a 6-digit code to $email. It expires in 10 minutes.',
                    compact: true,
                  ),
                  if (info != null && info.isNotEmpty) ...[
                    SizedBox(height: context.gap(16)),
                    PasswordResetNoticeBanner(message: info, isInfo: true),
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
                        ? () => context
                              .read<PasswordResetCubit>()
                              .requestResetCode(email)
                        : null,
                    child: Text(
                      state.resendCooldownSeconds > 0
                          ? 'Resend code in ${state.resendCooldownSeconds}s'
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
                    'Wrong email? Change address',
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
