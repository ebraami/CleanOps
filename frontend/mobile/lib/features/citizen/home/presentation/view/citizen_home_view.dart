import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/citizen/home/data/repositories/citizen_home_repository.dart';
import 'package:clean_ops/features/citizen/home/presentation/cubit/citizen_home_cubit.dart';
import 'package:clean_ops/features/citizen/home/presentation/cubit/citizen_home_state.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/area_impact_section.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/home_header.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/recent_reports_section.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/report_waste_button.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CitizenHomeView extends StatelessWidget {
  const CitizenHomeView({required this.repository, super.key});

  final CitizenHomeRepository repository;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CitizenHomeCubit(repository)..load(),
    child: const _CitizenHomeContent(),
  );
}

class _CitizenHomeContent extends StatelessWidget {
  const _CitizenHomeContent();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.surface, AppColors.authGradientBottom],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: BlocBuilder<CitizenHomeCubit, CitizenHomeState>(
          builder: (context, state) {
            final loading = state.status == CitizenHomeStatus.loading;
            return RefreshIndicator(
              color: AppColors.orange,
              onRefresh: context.read<CitizenHomeCubit>().load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    sliver: SliverList.list(
                      children: [
                        HomeHeader(
                          fullName: state.data?.fullName,
                          areaName: state.data?.areaName,
                        ),
                        const SizedBox(height: 16),
                        ReportWasteButton(
                          onTap: () => context.push('/citizen/report/new'),
                        ),
                        const SizedBox(height: 36),
                        if (state.status == CitizenHomeStatus.error) ...[
                          ErrorBanner(
                            title: 'Area overview unavailable',
                            message: state.errorMessage ?? 'Please try again.',
                          ),
                          TextButton(
                            onPressed: context.read<CitizenHomeCubit>().load,
                            child: const Text('Try Again'),
                          ),
                        ] else ...[
                          AreaImpactSection(data: state.data, isLoading: loading),
                          const SizedBox(height: 24),
                          RecentReportsSection(
                            reports: state.data?.recentReports ?? const [],
                            isLoading: loading,
                            onViewAll: () => context.go('/citizen/reports'),
                            onCreateReport: () =>
                                context.push('/citizen/report/new'),
                            onReportTap: (report) =>
                                context.push('/citizen/reports/${report.id}'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
    bottomNavigationBar: const CitizenBottomNav(currentPath: '/citizen/home'),
  );
}
