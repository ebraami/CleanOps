import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_view_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenSignupView extends StatelessWidget {
  const CitizenSignupView({this.onGoogleSignup, super.key});

  final VoidCallback? onGoogleSignup;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<CitizenSignupCubit>(),
      child: CitizenSignupViewBody(onGoogleSignup: onGoogleSignup),
    );
  }
}
