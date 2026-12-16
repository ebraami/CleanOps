import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_footer_link.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_banner_slot.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_brand_header.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_form_section.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_google_section.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class LoginViewBody extends StatefulWidget {
  const LoginViewBody({
    this.notice,
    this.banner,
    this.fieldErrors = const {},
    this.isLoading = false,
    this.isRateLimited = false,
    this.onLogin,
    this.onGoogleSignIn,
    this.onCreateAccount,
    super.key,
  });
  final LoginNotice? notice;
  final AuthBannerContent? banner;
  final Map<String, String> fieldErrors;
  final bool isLoading;
  final bool isRateLimited;
  final void Function(String email, String password)? onLogin;
  final VoidCallback? onGoogleSignIn;
  final VoidCallback? onCreateAccount;

  @override
  State<LoginViewBody> createState() => _LoginViewBodyState();
}

class _LoginViewBodyState extends State<LoginViewBody> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final formIsValid = _formKey.currentState?.validate() ?? false;
    final cubitIsValid = context.read<LoginFormCubit>().validate(
      email: _email.text,
      password: _password.text,
    );
    if (formIsValid && cubitIsValid) {
      widget.onLogin?.call(_email.text.trim(), _password.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                SizedBox(height: context.gap(20)),
                const LoginBrandHeader(),
                SizedBox(height: context.gap(16)),
                AuthPageHeading(
                  title: l10n.loginTitle,
                  subtitle: l10n.loginSubtitle,
                ),
                LoginBannerSlot(
                  stateBanner: widget.banner,
                  initialNotice: widget.notice,
                ),
                SizedBox(height: context.gap(24)),
                LoginFormSection(
                  emailController: _email,
                  passwordController: _password,
                  fieldErrors: widget.fieldErrors,
                  isLoading: widget.isLoading,
                  isRateLimited: widget.isRateLimited,
                  onFieldChanged: (field) =>
                      context.read<LoginFormCubit>().fieldChanged(field),
                  onSubmit: _submit,
                ),
                SizedBox(height: context.gap(26)),
                LoginGoogleSection(
                  isLoading: widget.isLoading,
                  onGoogleSignIn: widget.onGoogleSignIn ?? () {},
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(top: context.gap(24), bottom: 12),
              child: AuthFooterLink(
                prefix: l10n.noAccountPrefix,
                linkLabel: l10n.createAccountLink,
                onTap:
                    widget.onCreateAccount ??
                    () => context.push('/register-role'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
