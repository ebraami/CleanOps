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

        return SizedBox(
          width: double.infinity,
          height: 58,
          child: OutlinedButton(
            onPressed: isEnabled
                ? () {
                    context.read<CompanyApplicationCubit>().submitApplication();
                  }
                : null,
            style: OutlinedButton.styleFrom(
              backgroundColor: isEnabled
                  ? const Color(0xFFF58220)
                  : const Color(0xFFE9E9E9),
              foregroundColor: Colors.white,
              disabledForegroundColor: const Color(0xFF9CA3AF),
              side: BorderSide(
                color: isEnabled
                    ? const Color(0xFFF58220)
                    : const Color(0xFFD9DDE4),
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(29),
              ),
              elevation: 0,
            ),
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Submit Application',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        );
      },
    );
  }
}
