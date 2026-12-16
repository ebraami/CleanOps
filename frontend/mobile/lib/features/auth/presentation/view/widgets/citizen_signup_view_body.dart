import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_footer_link.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_terms_agreement.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_actions.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_fields.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_header.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CitizenSignupViewBody extends StatefulWidget {
  const CitizenSignupViewBody({
    this.isLoading = false,
    this.fieldErrors = const {},
    this.banner,
    this.onRegister,
    this.onGoogleSignup,
    super.key,
  });
  final bool isLoading;
  final Map<String, String> fieldErrors;
  final String? banner;
  final void Function(
    String fullName,
    String email,
    String password,
    String? phone,
  )?
  onRegister;
  final VoidCallback? onGoogleSignup;

  @override
  State<CitizenSignupViewBody> createState() => _CitizenSignupViewBodyState();
}

class _CitizenSignupViewBodyState extends State<CitizenSignupViewBody> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _filled = false;
  bool _termsAccepted = false;
  bool _termsError = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _syncFilled() {
    final value =
        _name.text.trim().isNotEmpty &&
        _email.text.trim().isNotEmpty &&
        _password.text.isNotEmpty &&
        _confirm.text.isNotEmpty;
    if (value != _filled) setState(() => _filled = value);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final formIsValid = _formKey.currentState?.validate() ?? false;
    final cubitIsValid = context.read<CitizenSignupCubit>().validate(
      fullName: _name.text,
      email: _email.text,
      phone: _phone.text,
      password: _password.text,
      confirmPassword: _confirm.text,
      termsAccepted: _termsAccepted,
    );
    setState(() => _termsError = !_termsAccepted);
    if (!formIsValid || !cubitIsValid) return;
    final phone = _phone.text.trim();
    widget.onRegister?.call(
      _name.text.trim(),
      _email.text.trim(),
      _password.text,
      phone.isEmpty ? null : phone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthGradientShell(
      child: Form(
        key: _formKey,
        onChanged: _syncFilled,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CitizenSignupHeader(
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/login'),
                ),
                if (widget.banner != null) ...[
                  SizedBox(height: context.gap(16)),
                  ErrorBanner(
                    title: 'Unable to create account',
                    message: widget.banner!,
                  ),
                ],
                SizedBox(height: context.gap(20)),
                CitizenSignupFields(
                  nameController: _name,
                  emailController: _email,
                  phoneController: _phone,
                  passwordController: _password,
                  confirmController: _confirm,
                  fieldErrors: widget.fieldErrors,
                  onFieldChanged: (field) =>
                      context.read<CitizenSignupCubit>().fieldChanged(field),
                  onPasswordChanged: () {
                    context.read<CitizenSignupCubit>().updatePassword(
                      _password.text,
                    );
                    if (_confirm.text.isNotEmpty) {
                      _formKey.currentState?.validate();
                    }
                  },
                ),
                SizedBox(height: context.gap(16)),
                AuthTermsAgreement(
                  value: _termsAccepted,
                  errorText: _termsError
                      ? 'Please accept the Terms of Service and Privacy Policy.'
                      : null,
                  onChanged: (value) => setState(() {
                    _termsAccepted = value ?? false;
                    if (_termsAccepted) _termsError = false;
                  }),
                ),
                SizedBox(height: context.gap(16)),
                CitizenSignupActions(
                  isEnabled: _filled && _termsAccepted,
                  isLoading: widget.isLoading,
                  onSubmit: _submit,
                  onGoogleSignup: widget.onGoogleSignup ?? () {},
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(top: context.gap(20), bottom: 12),
              child: AuthFooterLink(
                prefix: l10n.haveAccountPrefix,
                linkLabel: l10n.logInLink,
                onTap: () => context.go('/login'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
