import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_cubit.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_state.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/report_list_card.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_empty_state.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_filter_bar.dart';
import 'package:clean_ops/features/citizen/reports/presentation/view/widgets/reports_loading_card.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

class CitizenReportsView extends StatelessWidget {
  const CitizenReportsView({required this.repository, super.key});

  final CitizenReportsRepository repository;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CitizenReportsCubit(repository),
    child: const _CitizenReportsContent(),
  );
}

class _CitizenReportsContent extends StatefulWidget {
  const _CitizenReportsContent();

  @override
  State<_CitizenReportsContent> createState() => _CitizenReportsContentState();
}

class _CitizenReportsContentState extends State<_CitizenReportsContent> {
  @override
  void initState() {
    super.initState();
    // Render the initial state once before reading the synchronous local source.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CitizenReportsCubit>().load();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final inset = constraints.maxWidth < 360 ? 16.0 : 24.0;
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(inset, 26, inset, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'My Reports',
                          style: AppTextStyles.screenTitle,
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'New Report',
                        child: Material(
                          color: AppColors.orange,
                          shape: const CircleBorder(),
                          elevation: 4,
                          shadowColor: AppColors.orangeGlow,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context.push('/citizen/report/new'),
                            child: SizedBox.square(
                              dimension: 48,
                              child: Center(
                                child: SvgPicture.asset(
                                  'assets/images/figma/citizen_plus.svg',
                                  width: 24,
                                  height: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                BlocBuilder<CitizenReportsCubit, CitizenReportsState>(
                  builder: (context, state) => ReportsFilterBar(
                    selected: state.filter,
                    horizontalPadding: inset,
                    onSelected: context
                        .read<CitizenReportsCubit>()
                        .selectFilter,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: BlocBuilder<CitizenReportsCubit, CitizenReportsState>(
                    builder: (context, state) {
                      final cubit = context.read<CitizenReportsCubit>();
                      final reports = state.visibleReports;
                      return RefreshIndicator(
                        onRefresh: cubit.refresh,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(inset, 0, inset, 20),
                          children: [
                            if (state.status ==
                                CitizenReportsStatus.failure) ...[
                              const ErrorBanner(
                                title: 'Reports unavailable',
                                message:
                                    'Could not load your reports. Pull down to retry.',
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: cubit.refresh,
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: const Text('Retry'),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (state.status == CitizenReportsStatus.loading)
                              for (var i = 0; i < 4; i++) ...[
                                if (i > 0) const SizedBox(height: 12),
                                const ReportsLoadingCard(),
                              ]
                            else if (reports.isEmpty &&
                                state.status != CitizenReportsStatus.failure)
                              ReportsEmptyState(
                                filter: state.filter,
                                onClear: () => cubit.selectFilter(null),
                                onCreate: () =>
                                    context.push('/citizen/report/new'),
                              )
                            else
                              for (final (index, report)
                                  in reports.indexed) ...[
                                if (index > 0) const SizedBox(height: 12),
                                ReportListCard(
                                  report: report,
                                  onTap: () => context.push(
                                    '/citizen/reports/${report.id}',
                                  ),
                                ),
                              ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
    bottomNavigationBar: const CitizenBottomNav(
      currentPath: '/citizen/reports',
    ),
  );
}
