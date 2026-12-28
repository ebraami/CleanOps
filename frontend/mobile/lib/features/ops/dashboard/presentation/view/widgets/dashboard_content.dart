import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_cubit.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/ops_report_detail_view.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_report_card.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_summary.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_filter_bar.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class DashboardContent extends StatelessWidget {
  const DashboardContent({
    required this.state,
    required this.filters,
    super.key,
  });
  final OpsDashboardReady state;
  final List<ReportStatus?> filters;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<OpsDashboardCubit>();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        DashboardSummary(
          state: state,
          onFilter: cubit.selectFilter,
          onPendingProofs: () => context.go(
            '/ops/assignments?filter=PENDING_REVIEW',
            extra: <String, String>{'filter': 'PENDING_REVIEW'},
          ),
        ),
        const SizedBox(height: 24),
        Text('AREA REPORTS', style: AppTextStyles.sectionLabel),
        const SizedBox(height: 8),
        OpsFilterBar<ReportStatus?>(
          values: filters,
          selected: state.filter,
          labelFor: (filter) => filter?.displayLabel ?? 'All',
          onSelected: cubit.selectFilter,
        ),
        const SizedBox(height: 12),
        if (state.visibleReports.isEmpty)
          const DashboardSurface(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: Text('No reports for this filter.')),
            ),
          )
        else
          for (final report in state.visibleReports)
            DashboardReportCard(
              report: report,
              onTap: () {
                cubit.clearActionError();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BlocProvider.value(
                      value: cubit,
                      child: OpsReportDetailView(reportId: report.id),
                    ),
                  ),
                );
              },
            ),
      ],
    );
  }
}
