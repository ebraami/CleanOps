import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/widgets/company_application/application_header.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/widgets/company_application/application_submit_button.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/widgets/company_application/capacity_section.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/widgets/company_application/company_details_section.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/widgets/company_application/manager_account_section.dart';
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/company_application_cubit.dart';
import '../cubit/company_application_state.dart';

class CompanyApplicationView extends StatelessWidget {
  const CompanyApplicationView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<CompanyApplicationCubit>(),
      child: const _CompanyApplicationContent(),
    );
  }
}

class _CompanyApplicationContent extends StatelessWidget {
  const _CompanyApplicationContent();

  @override
  Widget build(BuildContext context) {
    return BlocListener<CompanyApplicationCubit, CompanyApplicationState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == CompanyApplicationStatus.success) {
          context.go(
            AppRouter.kPendingCompanyView,
            extra: PendingCompanyDisplayData(
              companyName: state.companyName,
              regionName: state.regionName,
              submittedAt: 'Submitted just now',
            ),
          );
        }

        if (state.status == CompanyApplicationStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'Something went wrong.'),
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF8F5),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ApplicationHeader(
                            onBackPressed: () => context.canPop()
                                ? context.pop()
                                : context.go(AppRouter.kRegisterRoleView),
                          ),
                          BlocBuilder<
                            CompanyApplicationCubit,
                            CompanyApplicationState
                          >(
                            buildWhen: (prev, curr) =>
                                prev.errorMessage != curr.errorMessage ||
                                prev.status != curr.status,
                            builder: (context, state) {
                              if (state.status !=
                                      CompanyApplicationStatus.failure ||
                                  state.errorMessage == null) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: ErrorBanner(
                                  title: 'Unable to submit application',
                                  message: state.errorMessage!,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 28),
                          const ManagerAccountSection(),
                          const SizedBox(height: 28),
                          const CompanyDetailsSection(),
                          const SizedBox(height: 28),
                          const CapacitySection(),
                          const SizedBox(height: 30),
                          const ApplicationSubmitButton(),
                          const SizedBox(height: 20),
                          Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Already have an account?',
                                  style: TextStyle(
                                    fontFamily: 'Plus Jakarta Sans',
                                    fontSize: 12,
                                    color: Color(0xFF4B5563),
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () => context.go(AppRouter.kLoginView),
                                  child: const Text(
                                    'Log in',
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: 12,
                                      color: Color(0xFFF58220),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
