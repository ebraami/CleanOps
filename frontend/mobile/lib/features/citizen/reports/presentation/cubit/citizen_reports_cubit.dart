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

  void load() => _readReports();

  Future<void> refresh() async => _readReports();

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
