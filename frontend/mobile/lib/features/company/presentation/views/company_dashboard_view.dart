import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

import '../cubit/company_dashboard_cubit.dart';
import '../cubit/company_dashboard_state.dart';
import '../company_ui_tokens.dart';
import 'widgets/dashboard/company_dashboard_header.dart';
import 'widgets/dashboard/company_kpi_grid.dart';
import 'widgets/dashboard/company_reports_by_area.dart';
import 'widgets/dashboard/company_reports_summary_card.dart';
import 'widgets/dashboard/company_setup_banner.dart';
import 'widgets/dashboard/company_staff_capacity_card.dart';
import 'widgets/navigation/company_bottom_nav.dart';

class CompanyDashboardView extends StatelessWidget {
  const CompanyDashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      body: SafeArea(
        child: BlocBuilder<CompanyDashboardCubit, CompanyDashboardState>(
          builder: (context, state) {
            if (state.status == CompanyDashboardStatus.initial ||
                (state.status == CompanyDashboardStatus.loading &&
                    state.profile == null)) {
              return const Center(
                child: CircularProgressIndicator(color: CompanyUiTokens.orange),
              );
            }

            if (state.status == CompanyDashboardStatus.failure &&
                state.profile == null) {
              return _DashboardError(
                message: state.errorMessage ?? 'Something went wrong.',
                onRetry: () {
                  context.read<CompanyDashboardCubit>().refresh();
                },
              );
            }

            return RefreshIndicator(
              color: CompanyUiTokens.orange,
              onRefresh: () {
                return context.read<CompanyDashboardCubit>().refresh();
              },
              child: _DashboardContent(state: state),
            );
          },
        ),
      ),
      bottomNavigationBar: CompanyBottomNav(
        currentIndex: 0,
        onTap: (index) {
          switch (index) {
            case 0:
              break;
            case 1:
              context.go('/company/profile');
              break;
            case 2:
              context.go('/company/staff');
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
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.state});

  final CompanyDashboardState state;

  @override
  Widget build(BuildContext context) {
    final isSetupMode = state.isSetupMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            CompanyUiTokens.screenHorizontalPadding,
            CompanyUiTokens.screenTopPadding,
            CompanyUiTokens.screenHorizontalPadding,
            CompanyUiTokens.screenBottomPadding,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  constraints.maxHeight -
                  CompanyUiTokens.screenTopPadding -
                  CompanyUiTokens.screenBottomPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CompanyDashboardHeader(
                  title: state.profile?.name ?? 'Dashboard',
                  onProfileTap: () {
                    context.push('/company/account');
                  },
                  subtitle: state.profile?.regionName.isNotEmpty == true
                      ? state.profile!.regionName
                      : "Here's what's happening with your company.",
                ),

                const SizedBox(height: 28),

                if (state.status == CompanyDashboardStatus.failure)
                  _InlineError(
                    message:
                        state.errorMessage ?? 'Could not refresh dashboard.',
                  ),

                if (isSetupMode) ...[
                  CompanySetupBanner(
                    onGoToTeams: () {
                      context.go('/company/teams-areas');
                    },
                  ),
                  const SizedBox(height: 24),
                ],

                Text('COMPANY KPIs', style: AppTextStyles.sectionLabel),
                const SizedBox(height: 12),

                CompanyKpiGrid(
                  items: [
                    CompanyKpiItem(
                      title: 'Resolution Rate',
                      value: '${(state.resolutionRate * 100).round()}%',
                      icon: Icons.check_circle_outline_rounded,
                      subtitle: isSetupMode ? 'No reports yet' : null,
                    ),
                    CompanyKpiItem(
                      title: 'Open Backlog',
                      value: '${state.openBacklogCount}',
                      icon: Icons.pending_actions_rounded,
                      subtitle: isSetupMode ? 'No reports yet' : null,
                    ),
                    CompanyKpiItem(
                      title: 'Active Teams',
                      value: '${state.activeTeamsCount}',
                      icon: Icons.groups_outlined,
                      subtitle:
                          '${state.activeTeamsCount} / ${state.totalTeamsCount} teams',
                    ),
                    CompanyKpiItem(
                      title: 'Escalated Tickets',
                      value: '${state.escalatedTicketsCount}',
                      icon: Icons.flag_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                CompanyStaffCapacityCard(
                  activeOperationsManagers: state.activeOperationsManagersCount,
                  pendingOperationsManagers:
                      state.pendingOperationsManagersCount,
                  maxOperationsManagers: state.maxOperationsManagers,
                  activeTeamMembers: state.activeTeamMembersCount,
                  pendingTeamMembers: state.pendingTeamMembersCount,
                  maxTeamMembers: state.maxTeamMembers,
                ),

                const SizedBox(height: 12),

                CompanyReportsSummaryCard(
                  totalReports: state.totalReportsCount,
                  resolvedReports: state.resolvedReportsCount,
                  onTap: () {
                    context.push('/company/reports');
                  },
                ),

                const SizedBox(height: 24),

                CompanyReportsByArea(
                  reports: state.reports,
                  onAreaTap: (_) => context.push('/company/reports'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: CompanyUiTokens.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load dashboard',
              textAlign: TextAlign.center,
              style: AppTextStyles.modalTitle,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 20),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CompanyUiTokens.rejectedBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CompanyUiTokens.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: CompanyUiTokens.error,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption.copyWith(
                color: CompanyUiTokens.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
