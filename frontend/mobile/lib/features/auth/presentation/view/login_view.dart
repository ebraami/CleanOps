import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/features/auth/presentation/models/login/login_notice.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_view_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LoginView extends StatelessWidget {
  const LoginView({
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
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<LoginFormCubit>(create: (_) => getIt<LoginFormCubit>()),
        BlocProvider<AuthLoginCubit>(create: (_) => getIt<AuthLoginCubit>()),
      ],
      child: LoginViewBody(
        notice: notice,
        banner: banner,
        fieldErrors: fieldErrors,
        isLoading: isLoading,
        isRateLimited: isRateLimited,
        onLogin: onLogin,
        onGoogleSignIn: onGoogleSignIn,
        onCreateAccount: onCreateAccount,
      ),
    );
  }
}
