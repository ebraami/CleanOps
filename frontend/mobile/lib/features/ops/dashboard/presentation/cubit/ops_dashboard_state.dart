import 'package:clean_ops/shared/domain/models/shared_models.dart';

sealed class OpsDashboardState {
  const OpsDashboardState();
}

final class OpsDashboardLoading extends OpsDashboardState {
  const OpsDashboardLoading();
}

final class OpsDashboardFailure extends OpsDashboardState {
  const OpsDashboardFailure(this.message);
  final String message;
}

enum OpsDashboardAction { retryAi, dispatch }

final class OpsDashboardReady extends OpsDashboardState {
  const OpsDashboardReady({
    required this.area,
    required this.team,
    required this.reports,
    required this.assignments,
    required this.pendingProofReviews,
    this.filter,
    this.busyReportId,
    this.action,
    this.actionError,
    this.errorAction,
    this.actionNotice,
  });

  final SharedArea area;
  final SharedTeam team;
  final List<SharedReport> reports;
  final List<SharedAssignment> assignments;
  final int pendingProofReviews;
  final ReportStatus? filter;
  final String? busyReportId;
  final OpsDashboardAction? action;
  final String? actionError;
  final OpsDashboardAction? errorAction;
  final String? actionNotice;

  List<SharedReport> get visibleReports => filter == null
      ? reports
      : reports.where((report) => report.status == filter).toList();

  int get openBacklog => reports
      .where(
        (report) =>
            report.status != ReportStatus.resolved &&
            report.status != ReportStatus.cancelled,
      )
      .length;

  int count(ReportStatus status) =>
      reports.where((report) => report.status == status).length;
}
