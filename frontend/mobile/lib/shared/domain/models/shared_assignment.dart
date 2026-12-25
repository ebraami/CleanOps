import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_proof.dart';
import 'package:clean_ops/shared/domain/models/shared_report.dart';
import 'package:clean_ops/shared/domain/models/shared_team.dart';
import 'package:clean_ops/shared/domain/models/shared_user_reference.dart';
import 'package:equatable/equatable.dart';

const _unchangedInstructions = Object();
const _unchangedStartedAt = Object();
const _unchangedCompletedAt = Object();

/// Shared Assignment contract used by both MOB-3B and MOB-3C.
///
/// Field names and types mirror the backend `AssignmentView` record.
class SharedAssignment extends Equatable {
  const SharedAssignment({
    required this.id,
    required this.reportId,
    required this.report,
    required this.teamId,
    required this.team,
    required this.operationsManager,
    required this.status,
    required this.assignedAt,
    this.instructions,
    this.startedAt,
    this.completedAt,
    this.proofs = const <SharedProof>[],
  });

  final String id;
  final String reportId;
  final SharedReport report;
  final String teamId;
  final SharedTeam team;
  final SharedUserReference operationsManager;
  final AssignmentStatus status;
  final String? instructions;
  final DateTime assignedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final List<SharedProof> proofs;

  SharedAssignment copyWith({
    String? id,
    String? reportId,
    SharedReport? report,
    String? teamId,
    SharedTeam? team,
    SharedUserReference? operationsManager,
    AssignmentStatus? status,
    Object? instructions = _unchangedInstructions,
    DateTime? assignedAt,
    Object? startedAt = _unchangedStartedAt,
    Object? completedAt = _unchangedCompletedAt,
    List<SharedProof>? proofs,
  }) {
    return SharedAssignment(
      id: id ?? this.id,
      reportId: reportId ?? this.reportId,
      report: report ?? this.report,
      teamId: teamId ?? this.teamId,
      team: team ?? this.team,
      operationsManager: operationsManager ?? this.operationsManager,
      status: status ?? this.status,
      instructions: identical(instructions, _unchangedInstructions)
          ? this.instructions
          : instructions as String?,
      assignedAt: assignedAt ?? this.assignedAt,
      startedAt: identical(startedAt, _unchangedStartedAt)
          ? this.startedAt
          : startedAt as DateTime?,
      completedAt: identical(completedAt, _unchangedCompletedAt)
          ? this.completedAt
          : completedAt as DateTime?,
      proofs: proofs ?? this.proofs,
    );
  }

  @override
  List<Object?> get props => [
    id,
    reportId,
    report,
    teamId,
    team,
    operationsManager,
    status,
    instructions,
    assignedAt,
    startedAt,
    completedAt,
    proofs,
  ];
}
