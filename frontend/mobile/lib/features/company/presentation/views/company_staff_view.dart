import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_state.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/navigation/company_bottom_nav.dart';

import 'widgets/staff/company_staff_components.dart';

class CompanyStaffView extends StatelessWidget {
  const CompanyStaffView({super.key});

  void _navigateTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/company/dashboard');
        break;
      case 1:
        context.go('/company/profile');
        break;
      case 2:
        break;
      case 3:
        context.go('/company/teams-areas');
        break;
      case 4:
        context.go('/company/tickets');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: CompanyUiTokens.background,
        bottomNavigationBar: CompanyBottomNav(
          currentIndex: 2,
          onTap: (index) => _navigateTab(context, index),
        ),
        body: SafeArea(
          child: BlocConsumer<CompanyStaffCubit, CompanyStaffState>(
            listenWhen: (previous, current) =>
                previous.successMessage != current.successMessage ||
                previous.errorMessage != current.errorMessage,
            listener: (context, state) {
              if (state.successMessage != null) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(state.successMessage!),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                context.read<CompanyStaffCubit>().clearMessages();
              } else if (state.errorMessage != null &&
                  state.processingStaffId == null &&
                  !state.isProcessing) {
                // Sheet-level errors render inline inside review/manage sheets (#158).
                final isModalRoute = ModalRoute.of(context)?.isCurrent == false;
                if (!isModalRoute) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(state.errorMessage!),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  context.read<CompanyStaffCubit>().clearMessages();
                }
              }
            },
            builder: (context, state) {
              if (state.status == CompanyStaffViewStatus.loading &&
                  !state.hasStaff) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: CompanyUiTokens.orange,
                  ),
                );
              }

              if (state.status == CompanyStaffViewStatus.failure &&
                  !state.hasStaff) {
                return CompanyStaffError(
                  message: state.errorMessage ?? 'Could not load staff.',
                  onRetry: () => context.read<CompanyStaffCubit>().loadStaff(),
                );
              }

              return Column(
                children: [
                  const CompanyStaffHeader(),
                  CompanyStaffTabs(
                    pendingCount: state.pendingCount,
                    operationsManagersCount: state.operationsManagersCount,
                    teamMembersCount: state.teamMembersCount,
                    rejectedCount: state.rejectedCount,
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        CompanyStaffList(
                          staff: state.pendingStaff,
                          teams: state.assignableTeams,
                          pending: true,
                        ),
                        CompanyStaffList(
                          staff: state.operationsManagers,
                          teams: state.assignableTeams,
                        ),
                        CompanyStaffList(
                          staff: state.teamMembers,
                          teams: state.assignableTeams,
                        ),
                        CompanyStaffList(
                          staff: state.rejectedStaff,
                          teams: state.assignableTeams,
                          rejected: true,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
