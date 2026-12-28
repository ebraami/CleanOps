import 'dart:async';

import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/cubit/report_details_state.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReportDetailsCubit extends Cubit<ReportDetailsState> {
  ReportDetailsCubit(this._repository, {required this.reportId})
    : super(const ReportDetailsState()) {
    _subscription = _repository.changes.listen((_) => _readReport());
  }

  final CitizenReportsRepository _repository;
  final String reportId;
  late final StreamSubscription<void> _subscription;

  bool get canEdit => state.report?.status.canEdit ?? false;

  bool get canDelete => canEdit;

  bool get canReopen => state.report?.status == CitizenReportStatus.resolved;

  void clearActionError() {
    if (isClosed || state.actionError == null) return;
    emit(state.copyWith(actionError: null));
  }

  void load() {
    if (!_repository.hasRemote) {
      _readReport();
      return;
    }
    final cached = _repository.getReportById(reportId);
    if (cached != null && !isClosed) {
      emit(
        state.copyWith(
          status: ReportDetailsStatus.loaded,
          report: cached,
          message: null,
          actionError: null,
        ),
      );
    }
    unawaited(_fetchRemote());
  }

  Future<void> retry() async {
    if (!_repository.hasRemote) {
      _readReport();
      return;
    }
    await _fetchRemote();
  }

  Future<void> _fetchRemote() async {
    if (isClosed) return;
    try {
      final report = await _repository.fetchReportByIdAsync(reportId);
      if (isClosed) return;
      if (report == null) {
        emit(
          state.copyWith(
            status: ReportDetailsStatus.notFound,
            report: null,
            message: 'This report could not be found.',
            actionError: null,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: ReportDetailsStatus.loaded,
          report: report,
          message: null,
          actionError: null,
        ),
      );
    } on DioException catch (error) {
      if (isClosed) return;
      if (error.response?.statusCode == 404) {
        emit(
          state.copyWith(
            status: ReportDetailsStatus.notFound,
            report: null,
            message: 'This report could not be found.',
            actionError: null,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: ReportDetailsStatus.error,
          message: 'Could not load this report. Try again.',
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: ReportDetailsStatus.error,
          message: 'Could not load this report. Try again.',
        ),
      );
    }
  }

  void _readReport() {
    if (isClosed) return;
    try {
      final report = _repository.getReportById(reportId);
      if (report == null) {
        emit(
          state.copyWith(
            status: ReportDetailsStatus.notFound,
            report: null,
            message: 'This report could not be found.',
            actionError: null,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: ReportDetailsStatus.loaded,
          report: report,
          message: null,
          actionError: null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: ReportDetailsStatus.error,
          message: 'Could not load this report. Try again.',
        ),
      );
    }
  }

  Future<bool> deleteReport() async {
    if (isClosed || state.isActionBusy || !canDelete) return false;
    emit(
      state.copyWith(action: ReportDetailsAction.deleting, actionError: null),
    );
    try {
      final cancelledReport = await _repository.deleteReportAsync(reportId);
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: ReportDetailsStatus.loaded,
          report: cancelledReport,
          message: null,
          action: ReportDetailsAction.none,
          actionError: null,
        ),
      );
      return true;
    } on DioException catch (error) {
      if (!isClosed) {
        final parsed = ProblemDetailParser.parse(error);
        _readReport();
        emit(
          state.copyWith(
            action: ReportDetailsAction.none,
            actionError: state.status == ReportDetailsStatus.notFound
                ? 'This report is no longer available.'
                : parsed?.detail ?? 'Could not delete this report. Try again.',
          ),
        );
      }
      return false;
    } catch (_) {
      if (!isClosed) {
        _readReport();
        emit(
          state.copyWith(
            action: ReportDetailsAction.none,
            actionError: state.status == ReportDetailsStatus.notFound
                ? 'This report is no longer available.'
                : 'Could not delete this report. Try again.',
          ),
        );
      }
      return false;
    }
  }

  Future<bool> reopenReport() async {
    if (isClosed || state.isActionBusy || !canReopen) return false;
    emit(
      state.copyWith(action: ReportDetailsAction.reopening, actionError: null),
    );
    try {
      final reopenedReport = await _repository.reopenReportAsync(reportId);
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: ReportDetailsStatus.loaded,
          report: reopenedReport,
          message: null,
          action: ReportDetailsAction.none,
          actionError: null,
        ),
      );
      return reopenedReport.status == CitizenReportStatus.reopened;
    } on DioException catch (error) {
      if (!isClosed) {
        final parsed = ProblemDetailParser.parse(error);
        _readReport();
        emit(
          state.copyWith(
            action: ReportDetailsAction.none,
            actionError: state.status == ReportDetailsStatus.notFound
                ? 'This report is no longer available.'
                : parsed?.detail ?? 'Could not reopen this report. Try again.',
          ),
        );
      }
      return false;
    } catch (_) {
      if (!isClosed) {
        _readReport();
        emit(
          state.copyWith(
            action: ReportDetailsAction.none,
            actionError: state.status == ReportDetailsStatus.notFound
                ? 'This report is no longer available.'
                : 'Could not reopen this report. Try again.',
          ),
        );
      }
      return false;
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
