import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

const citizenReportsFilters = <CitizenReportStatus?>[
  null,
  CitizenReportStatus.pendingAi,
  CitizenReportStatus.analyzed,
  CitizenReportStatus.assigned,
  CitizenReportStatus.inProgress,
  CitizenReportStatus.pendingReview,
  CitizenReportStatus.resolved,
  CitizenReportStatus.reopened,
  CitizenReportStatus.cancelled,
];

enum CitizenReportsStatus { loading, loaded, failure }

class CitizenReportsState {
  const CitizenReportsState({
    this.status = CitizenReportsStatus.loading,
    this.reports = const [],
    this.filter,
  });

  final CitizenReportsStatus status;
  final List<CitizenReport> reports;
  final CitizenReportStatus? filter;

  List<CitizenReport> get visibleReports => filter == null
      ? List.unmodifiable(
          reports.where(
            (report) => report.status != CitizenReportStatus.cancelled,
          ),
        )
      : List.unmodifiable(reports.where((report) => report.status == filter));
}
