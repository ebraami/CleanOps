import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/citizen_profile_view_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenProfileView extends StatelessWidget {
  const CitizenProfileView({
    required this.user,
    this.onSave,
    this.onLogout,
    this.onDeleteAccount,
    this.isSaving = false,
    this.isDeleting = false,
    this.errorMessage,
    super.key,
  });

  final ProfileDisplayData user;
  final void Function(String fullName, String phone)? onSave;
  final VoidCallback? onLogout;
  final VoidCallback? onDeleteAccount;
  final bool isSaving;
  final bool isDeleting;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ProfileCubit>(
          create: (_) => getIt<ProfileCubit>(param1: user),
        ),
        BlocProvider<DeleteAccountCubit>(
          create: (_) => getIt<DeleteAccountCubit>(),
        ),
      ],
      child: CitizenProfileViewBody(
        user: user,
        onSave: onSave,
        onLogout: onLogout,
        onDeleteAccount: onDeleteAccount,
        isSaving: isSaving,
        isDeleting: isDeleting,
        errorMessage: errorMessage,
      ),
    );
  }
}
