import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

const _unchangedReport = Object();
const _unchangedMessage = Object();

enum ReportDetailsStatus { loading, loaded, notFound, error }

enum ReportDetailsAction { none, deleting, reopening }

class ReportDetailsState {
  const ReportDetailsState({
    this.status = ReportDetailsStatus.loading,
    this.report,
    this.message,
    this.action = ReportDetailsAction.none,
    this.actionError,
  });

  final ReportDetailsStatus status;
  final CitizenReport? report;
  final String? message;
  final ReportDetailsAction action;
  final String? actionError;

  bool get isActionBusy => action != ReportDetailsAction.none;

  ReportDetailsState copyWith({
    ReportDetailsStatus? status,
    Object? report = _unchangedReport,
    Object? message = _unchangedMessage,
    ReportDetailsAction? action,
    Object? actionError = _unchangedMessage,
  }) => ReportDetailsState(
    status: status ?? this.status,
    report: identical(report, _unchangedReport)
        ? this.report
        : report as CitizenReport?,
    message: identical(message, _unchangedMessage)
        ? this.message
        : message as String?,
    action: action ?? this.action,
    actionError: identical(actionError, _unchangedMessage)
        ? this.actionError
        : actionError as String?,
  );
}
