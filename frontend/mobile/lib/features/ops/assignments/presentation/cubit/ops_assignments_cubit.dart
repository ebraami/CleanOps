import 'dart:async';

import 'package:clean_ops/features/ops/assignments/presentation/cubit/ops_assignments_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_conflict_exception.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_state.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const noSecondTeamMessage =
    'No second active Team covers this location, so the report cannot be re-routed. Keep the assignment or ask your Company Manager to add coverage.';

class OpsAssignmentsCubit extends Cubit<OpsAssignmentsState> {
  OpsAssignmentsCubit(
    this._repository, {
    this.operationsManagerId,
    AssignmentStatus? initialFilter,
    this.mockActionDelay = const Duration(milliseconds: 350),
  }) : _filter = initialFilter,
       super(const OpsAssignmentsLoading()) {
    _subscription = _repository.stateChanges.listen((_) => _refresh());
  }

  final SharedAssignmentRepository _repository;
  final String? operationsManagerId;
  final Duration mockActionDelay;
  late final StreamSubscription<SharedAssignmentState> _subscription;
  AssignmentStatus? _filter;
  AssignmentAction? _action;
  String? _busyId;
  String? _error;
  AssignmentAction? _errorAction;

  SharedTeam? get managerTeam {
    final effectiveManagerId =
        operationsManagerId ?? _repository.currentUser?.id;
    for (final candidate in _repository.teams()) {
      if (candidate.active &&
          (effectiveManagerId == null ||
              candidate.opsManagerId == effectiveManagerId)) {
        return candidate;
      }
    }
    return null;
  }

  SharedArea? get areaForTeam {
    final team = managerTeam;
    return team == null
        ? null
        : _repository
              .areas()
              .where(
                (area) =>
                    area.active &&
                    area.teamId == team.id &&
                    area.companyId == team.companyId,
              )
              .firstOrNull;
  }

  SharedArea? areaById(String id) => _repository.areaById(id);

  SharedCleaner? cleanerById(String id) =>
      _repository.cleaners().where((cleaner) => cleaner.id == id).firstOrNull;

  Future<void> load() async {
    if (isClosed) return;
    if (!_repository.hasRemote) {
      emit(const OpsAssignmentsLoading());
      _refresh();
      return;
    }
    if (state is! OpsAssignmentsReady) {
      emit(const OpsAssignmentsLoading());
    }
    try {
      await _repository.refreshFromRemote();
      if (!isClosed) _refresh();
    } catch (_) {
      if (!isClosed) {
        emit(
          const OpsAssignmentsFailure(
            'Assignments could not be loaded. Please try again.',
          ),
        );
      }
    }
  }

  void selectFilter(AssignmentStatus? filter) {
    _filter = filter;
    _refresh();
  }

  void clearError() {
    if (_error == null && _errorAction == null) return;
    _error = null;
    _errorAction = null;
    _refresh();
  }

  void _refresh() {
    if (isClosed) return;
    try {
      final team = managerTeam;
      if (team == null) {
        emit(
          const OpsAssignmentsFailure(
            'No active team is paired with this manager.',
          ),
        );
        return;
      }
      final assignments =
          _repository
              .assignments(operationsManagerId: team.opsManagerId)
              .toList()
            ..sort((a, b) => b.assignedAt.compareTo(a.assignedAt));
      emit(
        OpsAssignmentsReady(
          managerId: team.opsManagerId,
          assignments: List.unmodifiable(assignments),
          filter: _filter,
          action: _action,
          busyId: _busyId,
          error: _error,
          errorAction: _errorAction,
        ),
      );
    } catch (_) {
      emit(
        const OpsAssignmentsFailure(
          'Assignments could not be loaded. Please try again.',
        ),
      );
    }
  }

  Future<bool> cancel(String id) =>
      _run(id, AssignmentAction.cancel, (assignment, _) async {
        if (_repository.hasRemote) {
          await _repository.cancelAssignmentAsync(assignment.id);
        } else {
          _repository.cancelAssignment(assignment.id);
        }
      });

  Future<bool> review(
    String id,
    String proofId, {
    required bool approve,
    String? reviewNotes,
    String? rejectionReason,
  }) => _run(id, approve ? AssignmentAction.approve : AssignmentAction.reject, (
    assignment,
    managerId,
  ) async {
    final proof = assignment.proofs
        .where(
          (item) => item.id == proofId && item.assignmentId == assignment.id,
        )
        .firstOrNull;
    if (proof == null ||
        proof.reviewStatus != ProofReviewStatus.pending ||
        assignment.status != AssignmentStatus.pendingReview) {
      throw StateError('Proof is not pending for this assignment');
    }
    if (!approve &&
        (rejectionReason == null || rejectionReason.trim().isEmpty)) {
      throw ArgumentError('A rejection reason is required');
    }
    if (_repository.hasRemote) {
      await _repository.reviewProofAsync(
        proofId: proof.id,
        decision: approve
            ? ProofReviewStatus.approved
            : ProofReviewStatus.rejected,
        reviewedById: managerId,
        reviewNotes: approve ? reviewNotes : null,
        rejectionReason: approve ? null : rejectionReason,
      );
    } else {
      _repository.reviewProof(
        proofId: proof.id,
        decision: approve
            ? ProofReviewStatus.approved
            : ProofReviewStatus.rejected,
        reviewedById: managerId,
        reviewNotes: approve ? reviewNotes : null,
        rejectionReason: approve ? null : rejectionReason,
      );
    }
  });

  Future<bool> _run(
    String id,
    AssignmentAction action,
    FutureOr<void> Function(SharedAssignment, String) operation,
  ) async {
    final current = state;
    if (isClosed || _action != null || current is! OpsAssignmentsReady) {
      return false;
    }
    _action = action;
    _busyId = id;
    _error = null;
    _errorAction = null;
    _refresh();
    try {
      if (!_repository.hasRemote) {
        await Future<void>.delayed(mockActionDelay);
      }
      if (isClosed) return false;
      final assignment = _repository.assignmentById(id);
      if (assignment == null ||
          assignment.operationsManager.id != current.managerId) {
        throw StateError('Assignment unavailable');
      }
      await operation(assignment, current.managerId);
      return true;
    } on SharedAssignmentConflictException catch (error) {
      _errorAction = action;
      _error = error.reason == SharedConflictReason.noSecondTeamCoverage
          ? noSecondTeamMessage
          : error.message;
      return false;
    } catch (_) {
      _errorAction = action;
      _error = 'The operation could not be completed. Please try again.';
      return false;
    } finally {
      _action = null;
      _busyId = null;
      _refresh();
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
