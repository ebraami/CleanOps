import 'package:clean_ops/features/company/data/models/company_report.dart';

enum CompanyReportsStatus { initial, loading, success, empty, failure }

class CompanyReportsState {
  const CompanyReportsState({
    this.status = CompanyReportsStatus.initial,
    this.reports = const [],
    this.selectedReport,
    this.errorMessage,
  });

  final CompanyReportsStatus status;
  final List<CompanyReport> reports;
  final CompanyReport? selectedReport;
  final String? errorMessage;

  bool get isLoading => status == CompanyReportsStatus.loading;

  bool get hasReports => reports.isNotEmpty;

  bool get hasError => status == CompanyReportsStatus.failure;

  int get totalReports => reports.length;

  int get resolvedReports =>
      reports.where((report) => report.isResolved).length;

  int get openReports => reports.where((report) => !report.isResolved).length;

  CompanyReportsState copyWith({
    CompanyReportsStatus? status,
    List<CompanyReport>? reports,
    CompanyReport? selectedReport,
    bool clearSelectedReport = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CompanyReportsState(
      status: status ?? this.status,
      reports: reports ?? this.reports,
      selectedReport: clearSelectedReport
          ? null
          : selectedReport ?? this.selectedReport,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}
