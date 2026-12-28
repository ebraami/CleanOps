import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/company_profile.dart';
import '../../data/models/company_report.dart';
import '../../data/models/company_staff.dart';
import '../../data/models/company_team.dart';
import '../../data/models/company_ticket.dart';
import '../../data/repositories/company_manager_repository.dart';
import 'company_dashboard_state.dart';

class CompanyDashboardCubit extends Cubit<CompanyDashboardState> {
  CompanyDashboardCubit(this._repository)
    : super(const CompanyDashboardState());

  final CompanyManagerRepository _repository;

  StreamSubscription<void>? _changesSubscription;

  Future<void> loadDashboard() async {
    emit(
      state.copyWith(status: CompanyDashboardStatus.loading, clearError: true),
    );

    await _loadData();
    _listenToChanges();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait<Object>([
        _repository.getCompanyProfile(),
        _repository.getTeams(),
        _repository.getStaff(),
        _repository.getReports(),
        _repository.getEscalatedTickets(),
      ]);
      if (isClosed) return;

      final profile = results[0] as CompanyProfile;
      final teams = results[1] as List<CompanyTeam>;
      final staff = results[2] as List<CompanyStaff>;
      final reports = results[3] as List<CompanyReport>;
      final tickets = results[4] as List<CompanyTicket>;

      emit(
        CompanyDashboardState(
          status: CompanyDashboardStatus.success,
          profile: profile,
          teams: teams,
          staff: staff,
          reports: reports,
          escalatedTickets: tickets,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: CompanyDashboardStatus.failure,
          errorMessage: error.toString(),
        ),
      );
    }
  }

  void _listenToChanges() {
    if (_changesSubscription != null) return;

    _changesSubscription = _repository.watchChanges().listen(
      (_) => _refreshDashboard(),
      onError: (Object error) {
        if (isClosed) return;
        emit(
          state.copyWith(
            status: CompanyDashboardStatus.failure,
            errorMessage: error.toString(),
          ),
        );
      },
    );
  }

  Future<void> _refreshDashboard() async {
    await _loadData();
  }

  Future<void> refresh() async {
    emit(
      state.copyWith(status: CompanyDashboardStatus.loading, clearError: true),
    );

    await _loadData();
  }

  @override
  Future<void> close() async {
    await _changesSubscription?.cancel();
    await super.close();
  }
}
