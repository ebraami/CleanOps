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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: CompanyUiTokens.background,
        body: SafeArea(
          child: BlocConsumer<CompanyStaffCubit, CompanyStaffState>(
            listener: (context, state) {
              final message = state.successMessage ?? state.errorMessage;

              if (message != null) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(message),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );

                context.read<CompanyStaffCubit>().clearMessages();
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
                  Expanded(
                    child: Column(
                      children: [
                        const CompanyStaffHeader(),
                        CompanyStaffTabs(
                          pendingCount: state.pendingCount,
                          operationsManagersCount:
                              state.operationsManagersCount,
                          teamMembersCount: state.teamMembersCount,
                          rejectedCount: state.rejectedCount,
                        ),
                        Expanded(
                          child: TabBarView(
                            children: [
                              CompanyStaffList(
                                staff: state.pendingStaff,
                                teams: state.activeTeams,
                                pending: true,
                              ),
                              CompanyStaffList(
                                staff: state.operationsManagers,
                                teams: state.activeTeams,
                              ),
                              CompanyStaffList(
                                staff: state.teamMembers,
                                teams: state.activeTeams,
                              ),
                              CompanyStaffList(
                                staff: state.rejectedStaff,
                                teams: state.activeTeams,
                                rejected: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  CompanyBottomNav(
                    currentIndex: 2,
                    onTap: (index) {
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
                    },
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
