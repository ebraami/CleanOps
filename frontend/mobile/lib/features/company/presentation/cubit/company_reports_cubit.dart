import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:clean_ops/features/company/data/models/company_report.dart';
import 'package:clean_ops/features/company/data/repositories/company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/mock_company_manager_repository.dart';

import 'company_reports_state.dart';

class CompanyReportsCubit extends Cubit<CompanyReportsState> {
  CompanyReportsCubit(this._repository) : super(const CompanyReportsState());

  final CompanyManagerRepository _repository;

  StreamSubscription<void>? _changesSubscription;

  Future<void> loadReports() async {
    emit(
      state.copyWith(status: CompanyReportsStatus.loading, clearError: true),
    );

    await _fetchReports();
    _listenToChanges();
  }

  Future<void> refresh() async {
    await _fetchReports();
  }

  Future<void> _fetchReports() async {
    try {
      final reports = await _repository.getReports();

      if (isClosed) return;

      emit(
        state.copyWith(
          status: reports.isEmpty
              ? CompanyReportsStatus.empty
              : CompanyReportsStatus.success,
          reports: reports,
          clearError: true,
        ),
      );
    } on CompanyManagerException catch (error) {
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyReportsStatus.failure,
          errorMessage: error.message,
        ),
      );
    } catch (_) {
      if (isClosed) return;

      emit(
        state.copyWith(
          status: CompanyReportsStatus.failure,
          errorMessage: 'Could not load company reports. Please try again.',
        ),
      );
    }
  }

  Future<CompanyReport?> loadReportById(String reportId) async {
    if (!isClosed) {
      emit(
        state.copyWith(
          status: CompanyReportsStatus.loading,
          clearSelectedReport: true,
          clearError: true,
        ),
      );
    }
    try {
      final report = await _repository.getReportById(reportId);

      if (isClosed) return report;

      emit(
        state.copyWith(
          status: CompanyReportsStatus.success,
          selectedReport: report,
          clearError: true,
        ),
      );

      return report;
    } on CompanyManagerException catch (error) {
      if (isClosed) return null;

      emit(
        state.copyWith(
          status: CompanyReportsStatus.failure,
          errorMessage: error.message,
        ),
      );
      return null;
    } catch (_) {
      if (isClosed) return null;

      emit(
        state.copyWith(
          status: CompanyReportsStatus.failure,
          errorMessage: 'Could not load report details. Please try again.',
        ),
      );

      return null;
    }
  }

  void clearSelectedReport() {
    emit(state.copyWith(clearSelectedReport: true));
  }

  void clearError() {
    emit(state.copyWith(clearError: true));
  }

  void _listenToChanges() {
    _changesSubscription ??= _repository.watchChanges().listen((_) {
      if (!isClosed) {
        refresh();
      }
    });
  }

  @override
  Future<void> close() async {
    await _changesSubscription?.cancel();
    return super.close();
  }
}
