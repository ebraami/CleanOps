import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_state.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_footer_link.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_gradient_shell.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_terms_agreement.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_actions.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_fields.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_header.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CitizenSignupViewBody extends StatefulWidget {
  const CitizenSignupViewBody({this.onGoogleSignup, super.key});

  final VoidCallback? onGoogleSignup;

  @override
  State<CitizenSignupViewBody> createState() => _CitizenSignupViewBodyState();
}

class _CitizenSignupViewBodyState extends State<CitizenSignupViewBody> {
  final _formKey = GlobalKey<FormState>();
  final _confirmFieldKey = GlobalKey<FormFieldState<String>>();
  final _scrollController = ScrollController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _filled = false;
  bool _termsAccepted = false;
  bool _termsError = false;
  bool _wasGoogleLoading = false;

  @override
  void dispose() {
    _scrollController.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _scrollToTopBanner() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scrollController.hasClients ||
          _scrollController.offset <= 0) {
        return;
      }
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _syncFilled() {
    final value =
        _name.text.trim().isNotEmpty &&
        _email.text.trim().isNotEmpty &&
        _password.text.isNotEmpty &&
        _confirm.text.isNotEmpty;

    if (value != _filled) {
      setState(() => _filled = value);
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    final formIsValid = _formKey.currentState?.validate() ?? false;

    final cubit = context.read<CitizenSignupCubit>();

    final cubitIsValid = cubit.validate(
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

    cubit.registerCitizen(
      fullName: _name.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
      phone: phone.isEmpty ? null : phone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<CitizenSignupCubit, CitizenSignupState>(
      listener: (context, state) {
        final canceledGoogle =
            _wasGoogleLoading &&
            !state.isGoogleLoading &&
            state.status == CitizenSignupStatus.initial;
        _wasGoogleLoading = state.isGoogleLoading;

        if (state.isSuccess && state.registerResponse != null) {
          AppRouter.setActiveSessionUser(state.registerResponse!.user);
          final destination = AuthSessionNavigator.resolve(
            state.registerResponse!.user,
          );
          if (destination.isAllowed) {
            context.go(destination.route!, extra: destination.extra);
          }
        } else if (state.status == CitizenSignupStatus.failure &&
            state.generalError != null) {
          _scrollToTopBanner();
        } else if (canceledGoogle) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Google Sign-In did not complete. Please select a Google account or try again.',
                ),
              ),
            );
        }
      },
      builder: (context, state) {
        return AuthGradientShell(
          scrollController: _scrollController,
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
                      onBack: () => context.canPop()
                          ? context.pop()
                          : context.go(AppRouter.kLoginView),
                    ),
                    if (state.generalError != null) ...[
                      SizedBox(height: context.gap(16)),
                      ErrorBanner(
                        title: 'Unable to create account',
                        message: state.generalError!,
                      ),
                    ],
                    SizedBox(height: context.gap(20)),
                    CitizenSignupFields(
                      nameController: _name,
                      emailController: _email,
                      phoneController: _phone,
                      passwordController: _password,
                      confirmController: _confirm,
                      confirmFieldKey: _confirmFieldKey,
                      enabled: !state.isLoading,
                      fieldErrors: state.fieldErrors,
                      onFieldChanged: (field) => context
                          .read<CitizenSignupCubit>()
                          .fieldChanged(field),
                      onPasswordChanged: () {
                        context.read<CitizenSignupCubit>().updatePassword(
                          _password.text,
                        );

                        if (_confirm.text.isNotEmpty) {
                          _confirmFieldKey.currentState?.validate();
                        }
                      },
                    ),
                    if (state.fieldErrors['email'] ==
                        'Email is already registered.') ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          TextButton(
                            onPressed: () => context.go(AppRouter.kLoginView),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Log In'),
                          ),
                          TextButton(
                            onPressed: () => context.push(
                              AppRouter.kForgotPasswordView,
                              extra: _email.text.trim(),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Forgot Password?'),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: context.gap(16)),
                    AuthTermsAgreement(
                      value: _termsAccepted,
                      errorText: _termsError
                          ? CitizenSignupCubit.termsError
                          : null,
                      onChanged: state.isLoading
                          ? (_) {}
                          : (value) => setState(() {
                              _termsAccepted = value ?? false;
                              if (_termsAccepted) _termsError = false;
                            }),
                    ),
                    SizedBox(height: context.gap(16)),
                    CitizenSignupActions(
                      isEnabled: _filled && _termsAccepted,
                      isLoading: state.isLoading,
                      isGoogleLoading: state.isGoogleLoading,
                      onSubmit: _submit,
                      onGoogleSignup:
                          widget.onGoogleSignup ??
                          () => context
                              .read<CitizenSignupCubit>()
                              .signUpWithGoogle(),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.only(top: context.gap(20), bottom: 12),
                  child: AuthFooterLink(
                    prefix: l10n.haveAccountPrefix,
                    linkLabel: l10n.logInLink,
                    onTap: () => context.go(AppRouter.kLoginView),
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
