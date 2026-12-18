import 'dart:async';

import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_state.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CitizenReportsCubit extends Cubit<CitizenReportsState> {
  CitizenReportsCubit(this._repository) : super(const CitizenReportsState()) {
    _subscription = _repository.changes.listen((_) {
      if (state.status != CitizenReportsStatus.loading) _readReports();
    });
  }

  final CitizenReportsRepository _repository;
  late final StreamSubscription<void> _subscription;

  void load() {
    if (!_repository.hasRemote) {
      _readReports();
      return;
    }
    unawaited(_refreshRemote(showLoading: state.reports.isEmpty));
  }

  Future<void> refresh() async {
    if (!_repository.hasRemote) {
      _readReports();
      return;
    }
    await _refreshRemote(showLoading: false);
  }

  Future<void> _refreshRemote({required bool showLoading}) async {
    if (isClosed) return;
    if (showLoading) {
      emit(
        CitizenReportsState(
          status: CitizenReportsStatus.loading,
          reports: state.reports,
          filter: state.filter,
        ),
      );
    }
    try {
      final reports = await _repository.refreshFromRemote(notify: false);
      if (isClosed) return;
      emit(
        CitizenReportsState(
          status: CitizenReportsStatus.loaded,
          reports: reports,
          filter: state.filter,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        CitizenReportsState(
          status: CitizenReportsStatus.failure,
          reports: state.reports,
          filter: state.filter,
        ),
      );
    }
  }

  void selectFilter(CitizenReportStatus? filter) {
    if (isClosed ||
        !citizenReportsFilters.contains(filter) ||
        filter == state.filter) {
      return;
    }
    emit(
      CitizenReportsState(
        status: state.status,
        reports: state.reports,
        filter: filter,
      ),
    );
  }

  void _readReports() {
    if (isClosed) return;
    try {
      emit(
        CitizenReportsState(
          status: CitizenReportsStatus.loaded,
          reports: _repository.getReports(),
          filter: state.filter,
        ),
      );
    } catch (_) {
      // Preserve the last snapshot if the local source cannot be read.
      emit(
        CitizenReportsState(
          status: CitizenReportsStatus.failure,
          reports: state.reports,
          filter: state.filter,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
