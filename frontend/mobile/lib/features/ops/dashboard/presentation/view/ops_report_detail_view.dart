import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_cubit.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_timeline.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dispatch_sheet.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/report_ai_assessment.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/report_overview.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class OpsReportDetailView extends StatelessWidget {
  const OpsReportDetailView({required this.reportId, super.key});
  final String reportId;

  static const _activeAssignmentStatuses = <AssignmentStatus>{
    AssignmentStatus.assigned,
    AssignmentStatus.inProgress,
    AssignmentStatus.pendingReview,
  };

  Future<void> _dispatch(BuildContext context, SharedReport report) async {
    final cubit = context.read<OpsDashboardCubit>();
    cubit.clearActionError();
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: DispatchSheet(report: report),
      ),
    );
    if (!cubit.isClosed) cubit.clearActionError();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    appBar: AppBar(title: const Text('Report Details')),
    body: BlocBuilder<OpsDashboardCubit, OpsDashboardState>(
      builder: (context, state) {
        if (state is! OpsDashboardReady) {
          return const Center(child: Text('Dashboard unavailable'));
        }
        final cubit = context.read<OpsDashboardCubit>();
        final report = state.reports
            .where((item) => item.id == reportId)
            .firstOrNull;
        if (report == null) {
          return const Center(child: Text('Report not found'));
        }
        final canDispatch =
            report.status == ReportStatus.analyzed ||
            report.status == ReportStatus.pendingAi ||
            report.status == ReportStatus.reopened;
        final assignment = state.assignments
            .where(
              (item) =>
                  item.reportId == report.id &&
                  _activeAssignmentStatuses.contains(item.status),
            )
            .firstOrNull;
        final busy = state.action != null;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (report.status == ReportStatus.reopened) ...[
                const Text(
                  'Reopened report',
                  style: TextStyle(
                    color: AppColors.errorTitle,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ReportOverview(report: report, area: state.area),
              const SizedBox(height: 16),
              ReportAiAssessment(report: report),
              const SizedBox(height: 16),
              DashboardSurface(
                child: DashboardTimeline(
                  report: report,
                  assignments: state.assignments,
                ),
              ),
              if (assignment != null) ...[
                const SizedBox(height: 16),
                DashboardSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Assignment', style: AppTextStyles.secondaryButton),
                      Text(assignment.team.name, style: AppTextStyles.caption),
                      TextButton(
                        onPressed: () => context.go(
                          '/ops/assignments',
                          extra: <String, String>{
                            'assignmentId': assignment.id,
                            'reportId': report.id,
                          },
                        ),
                        child: const Text('View in Assignments'),
                      ),
                    ],
                  ),
                ),
              ],
              if (state.actionNotice != null) ...[
                const SizedBox(height: 12),
                Semantics(liveRegion: true, child: Text(state.actionNotice!)),
              ],
              if (state.actionError != null &&
                  state.errorAction == OpsDashboardAction.retryAi) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.actionError!,
                    style: const TextStyle(color: AppColors.errorTitle),
                  ),
                ),
              ],
              if (report.status == ReportStatus.pendingAi) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: AppColors.surface,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: busy ? null : () => cubit.retryAi(report.id),
                  icon:
                      state.action == OpsDashboardAction.retryAi &&
                          state.busyReportId == report.id
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, color: AppColors.orange),
                  label: Text(
                    state.action == OpsDashboardAction.retryAi &&
                            state.busyReportId == report.id
                        ? 'Retrying…'
                        : 'Retry AI Analysis',
                  ),
                ),
              ],
              if (canDispatch) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    side: const BorderSide(color: AppColors.orange),
                    backgroundColor: AppColors.surface,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: busy ? null : () => _dispatch(context, report),
                  child: const Text('Dispatch'),
                ),
              ],
            ],
          ),
          ),
        );
      },
    ),
  );
}
