import 'dart:async';

import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_state.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OpsDashboardCubit extends Cubit<OpsDashboardState> {
  OpsDashboardCubit(
    this._repository, {
    this.operationsManagerId,
    this.mockActionDelay = const Duration(milliseconds: 350),
  }) : super(const OpsDashboardLoading()) {
    _subscription = _repository.stateChanges.listen((_) => _refresh());
  }

  final SharedAssignmentRepository _repository;
  // The mock app has no Ops session yet. An explicit ID can select another pair.
  final String? operationsManagerId;
  // Simulates the pending state of the in-memory action without network I/O.
  final Duration mockActionDelay;
  late final StreamSubscription<SharedAssignmentState> _subscription;
  ReportStatus? _filter;
  String? _busyReportId;
  OpsDashboardAction? _action;
  String? _actionError;
  OpsDashboardAction? _errorAction;
  String? _actionNotice;

  Future<void> load() async {
    if (!_repository.hasRemote) {
      _refresh();
      return;
    }
    if (isClosed) return;
    if (state is! OpsDashboardReady) {
      emit(const OpsDashboardLoading());
    }
    try {
      await _repository.refreshFromRemote();
      if (!isClosed) _refresh();
    } catch (_) {
      if (!isClosed) {
        emit(
          const OpsDashboardFailure(
            'Could not load dashboard. Please check your connection and try again.',
          ),
        );
      }
    }
  }

  void selectFilter(ReportStatus? filter) {
    _filter = filter;
    _refresh();
  }

  void clearActionError() {
    if (_actionError == null && _actionNotice == null) return;
    _actionError = null;
    _errorAction = null;
    _actionNotice = null;
    _refresh();
  }

  void _refresh() {
    if (isClosed) return;
    final effectiveManagerId =
        operationsManagerId ?? _repository.currentUser?.id;
    SharedTeam? team;
    for (final candidate in _repository.teams()) {
      if (candidate.active &&
          (effectiveManagerId == null ||
              candidate.opsManagerId == effectiveManagerId)) {
        team = candidate;
        break;
      }
    }
    SharedArea? area;
    if (team != null) {
      for (final candidate in _repository.areas()) {
        if (candidate.active &&
            candidate.teamId == team.id &&
            candidate.companyId == team.companyId) {
          area = candidate;
          break;
        }
      }
    }
    if (team == null || area == null) {
      emit(
        const OpsDashboardFailure(
          'No active team and area are paired with this manager.',
        ),
      );
      return;
    }
    emit(
      OpsDashboardReady(
        area: area,
        team: team.copyWith(
          activeCleanersCount: _repository
              .cleaners(teamId: team.id)
              .where(
                (cleaner) =>
                    cleaner.companyId == team!.companyId &&
                    cleaner.role == 'TEAM_MEMBER' &&
                    cleaner.accountStatus == 'ACTIVE',
              )
              .length,
        ),
        reports: _repository.reports(areaId: area.id),
        assignments: _repository.assignments(
          operationsManagerId: team.opsManagerId,
        ),
        pendingProofReviews: _repository
            .assignments(
              status: AssignmentStatus.pendingReview,
              operationsManagerId: team.opsManagerId,
            )
            .length,
        filter: _filter,
        busyReportId: _busyReportId,
        action: _action,
        actionError: _actionError,
        errorAction: _errorAction,
        actionNotice: _actionNotice,
      ),
    );
  }

  Future<bool> retryAi(String reportId) async {
    final success = await _run(
      reportId,
      OpsDashboardAction.retryAi,
      (team) async {
        if (_repository.hasRemote) {
          await _repository.retryAiAnalysisAsync(
            reportId: reportId,
            operationsManagerId: team.opsManagerId,
          );
        } else {
          _repository.retryAiAnalysis(
            reportId: reportId,
            operationsManagerId: team.opsManagerId,
          );
        }
      },
    );
    if (success && !isClosed) {
      _actionNotice =
          _repository.reportById(reportId)?.status == ReportStatus.pendingAi
          ? 'AI analysis is still unavailable. Please try again later.'
          : 'AI analysis completed.';
      _refresh();
    }
    return success;
  }

  Future<bool> dispatch(String reportId, String? instructions) => _run(
    reportId,
    OpsDashboardAction.dispatch,
    (team) async {
      if (_repository.hasRemote) {
        await _repository.dispatchReportAsync(
          reportId: reportId,
          teamId: team.id,
          operationsManagerId: team.opsManagerId,
          instructions: instructions,
        );
      } else {
        _repository.dispatchReport(
          reportId: reportId,
          teamId: team.id,
          operationsManagerId: team.opsManagerId,
          instructions: instructions,
        );
      }
    },
  );

  Future<bool> _run(
    String reportId,
    OpsDashboardAction action,
    FutureOr<void> Function(SharedTeam) operation,
  ) async {
    final current = state;
    if (isClosed || _action != null || current is! OpsDashboardReady) {
      return false;
    }
    _busyReportId = reportId;
    _action = action;
    _actionError = null;
    _errorAction = null;
    _actionNotice = null;
    _refresh();
    try {
      if (!_repository.hasRemote) {
        await Future<void>.delayed(mockActionDelay);
      }
      if (isClosed) return false;
      await operation(current.team);
      return true;
    } on SharedAssignmentConflictException catch (error) {
      _errorAction = action;
      _actionError = error.reason == SharedConflictReason.activeAssignment
          ? 'This report already has an active assignment.'
          : error.message;
      return false;
    } catch (_) {
      _errorAction = action;
      _actionError = 'The operation could not be completed. Please try again.';
      return false;
    } finally {
      _busyReportId = null;
      _action = null;
      _refresh();
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
