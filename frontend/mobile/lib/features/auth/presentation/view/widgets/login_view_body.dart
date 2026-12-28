import 'dart:async';

import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/app_preferences.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_state.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_state.dart';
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
  final _scrollController = ScrollController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  static const _prefs = AppPreferences();

  bool _wasGoogleLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.notice == LoginNotice.sessionExpired) {
      unawaited(_prefillLastEmail());
    }
  }

  Future<void> _prefillLastEmail() async {
    final saved = await _prefs.getLastEmail();
    if (!mounted || saved == null || saved.isEmpty || _email.text.isNotEmpty) {
      return;
    }
    _email.text = saved;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _email.dispose();
    _password.dispose();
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

  void _submit() {
    FocusScope.of(context).unfocus();

    final formIsValid = _formKey.currentState?.validate() ?? false;

    final cubitIsValid = context.read<LoginFormCubit>().validate(
      email: _email.text,
      password: _password.text,
    );

    if (!formIsValid || !cubitIsValid) return;

    if (widget.onLogin != null) {
      widget.onLogin!(_email.text.trim(), _password.text);
      return;
    }

    context.read<AuthLoginCubit>().login(
      email: _email.text.trim(),
      password: _password.text,
    );
  }

  void _handleLoginSuccess(AuthLoginState state) {
    final response = state.loginResponse;
    if (response == null) return;

    AppRouter.clearAllCaches();
    AppRouter.setActiveSessionUser(response.user);
    unawaited(_prefs.saveLastEmail(response.user.email));

    final destination = AuthSessionNavigator.resolve(response.user);
    if (!destination.isAllowed) return;

    context.go(destination.route!, extra: destination.extra);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<AuthLoginCubit, AuthLoginState>(
      listener: (context, state) {
        final canceledGoogle =
            _wasGoogleLoading &&
            !state.isGoogleLoading &&
            state.status == AuthLoginStatus.initial;
        _wasGoogleLoading = state.isGoogleLoading;

        if (state.status == AuthLoginStatus.success) {
          _handleLoginSuccess(state);
        } else if (state.status == AuthLoginStatus.failure &&
            state.banner != null) {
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
        final isLoading = state.isLoading || widget.isLoading;
        final isGoogleLoading = state.isGoogleLoading;
        final isEmailLoading = isLoading && !isGoogleLoading;
        final activeBanner = state.banner ?? widget.banner;
        final effectiveRateLimited =
            widget.isRateLimited || state.isRateLimited;

        return BlocBuilder<LoginFormCubit, LoginFormState>(
          builder: (context, formState) {
            final mergedErrors = <String, String>{
              ...formState.fieldErrors,
              ...widget.fieldErrors,
            };

            return AuthGradientShell(
              scrollController: _scrollController,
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
                          stateBanner: activeBanner,
                          initialNotice: widget.notice,
                        ),
                        SizedBox(height: context.gap(24)),
                        LoginFormSection(
                          emailController: _email,
                          passwordController: _password,
                          fieldErrors: mergedErrors,
                          isLoading: isEmailLoading,
                          isInteractionDisabled: isLoading,
                          isRateLimited: effectiveRateLimited,
                          rateLimitSecondsRemaining:
                              state.rateLimitSecondsRemaining,
                          onFieldChanged: (field) {
                            context.read<LoginFormCubit>().fieldChanged(field);
                          },
                          onForgotPassword: () => context.push(
                            '/auth/forgot-password',
                            extra: _email.text.trim(),
                          ),
                          onSubmit: _submit,
                        ),
                        SizedBox(height: context.gap(26)),
                        LoginGoogleSection(
                          isLoading: isLoading,
                          isGoogleLoading: isGoogleLoading,
                          onGoogleSignIn:
                              widget.onGoogleSignIn ??
                              () => context
                                  .read<AuthLoginCubit>()
                                  .loginWithGoogle(),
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
          },
        );
      },
    );
  }
}
