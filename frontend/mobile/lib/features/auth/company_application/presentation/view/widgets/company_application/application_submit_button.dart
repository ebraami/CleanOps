import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ApplicationSubmitButton extends StatelessWidget {
  const ApplicationSubmitButton({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyApplicationCubit, CompanyApplicationState>(
      builder: (context, state) {
        final isLoading = state.status == CompanyApplicationStatus.submitting;
        final isEnabled = state.isFormValid && !isLoading;

        return PrimaryButton(
          label: 'Submit Application',
          loadingLabel: 'Submitting…',
          isLoading: isLoading,
          onPressed: isEnabled
              ? () =>
                    context.read<CompanyApplicationCubit>().submitApplication()
              : null,
        );
      },
    );
  }
}
