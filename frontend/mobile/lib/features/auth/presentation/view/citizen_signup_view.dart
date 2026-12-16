import 'package:clean_ops/core/di/dependency_injection.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_view_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';

class CitizenSignupView extends StatelessWidget {
  const CitizenSignupView({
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
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => DependencyInjection.instance.get<CitizenSignupCubit>(),
    child: CitizenSignupViewBody(
      isLoading: isLoading,
      fieldErrors: fieldErrors,
      banner: banner,
      onRegister: onRegister,
      onGoogleSignup: onGoogleSignup,
    ),
  );
}
