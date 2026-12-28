import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_state.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_footer_link.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_form_field.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_reset_notice_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({this.initialEmail = '', super.key});

  final String initialEmail;

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final cubit = context.read<PasswordResetCubit>();
    final ok = await cubit.requestResetCode(_emailController.text);
    if (!mounted || !ok) return;

    context.push(
      '/auth/forgot-password/check-email',
      extra: PasswordResetArgs(
        email: _emailController.text.trim(),
        serverMessage: cubit.state.infoMessage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final emailValid = Validators.email(_emailController.text) == null;
        return AuthGradientShell(
          child: Form(
            key: _formKey,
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
                        onPressed: () =>
                            context.canPop() ? context.pop() : context.go('/login'),
                      ),
                    ),
                    SizedBox(height: context.gap(16)),
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: const BoxDecoration(
                          color: AppColors.sky,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_reset_rounded,
                          size: 40,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                    SizedBox(height: context.gap(20)),
                    const AuthPageHeading(
                      title: 'Forgot Password',
                      subtitle:
                          'Enter your email address and, if an eligible account exists, we will send a 6-digit verification code.',
                      compact: true,
                    ),
                    if (state.errorMessage != null) ...[
                      SizedBox(height: context.gap(18)),
                      PasswordResetNoticeBanner(
                        message: state.errorMessage!,
                        isWarning: state.isRateLimited,
                      ),
                    ],
                    SizedBox(height: context.gap(26)),
                    AuthFormField(
                      hint: 'Email address',
                      iconAsset: 'icon_mail.svg',
                      controller: _emailController,
                      maxLength: 255,
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.email,
                      onChanged: (_) {
                        context.read<PasswordResetCubit>().clearMessages();
                        setState(() {});
                      },
                    ),
                    SizedBox(height: context.gap(24)),
                    PrimaryButton(
                      label: 'Send Reset Code',
                      loadingLabel: 'Sending code...',
                      isLoading: state.isLoading,
                      onPressed: state.isLoading || !emailValid || state.isRateLimited
                          ? null
                          : _submit,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 12),
                  child: AuthFooterLink(
                    prefix: 'Remembered your password? ',
                    linkLabel: 'Back to Sign In',
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/login'),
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
