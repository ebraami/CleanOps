import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:equatable/equatable.dart';

/// Immutable repository snapshot consumed by Ops and Crew state layers.
class SharedAssignmentState extends Equatable {
  const SharedAssignmentState({
    required List<SharedArea> areas,
    required List<SharedTeam> teams,
    required List<SharedCleaner> cleaners,
    required List<SharedReport> reports,
    required List<SharedAssignment> assignments,
    required List<SharedProof> proofs,
  }) : _areas = areas,
       _teams = teams,
       _cleaners = cleaners,
       _reports = reports,
       _assignments = assignments,
       _proofs = proofs;

  final List<SharedArea> _areas;
  final List<SharedTeam> _teams;
  final List<SharedCleaner> _cleaners;
  final List<SharedReport> _reports;
  final List<SharedAssignment> _assignments;
  final List<SharedProof> _proofs;

  List<SharedArea> get areas => List.unmodifiable(_areas);
  List<SharedTeam> get teams => List.unmodifiable(_teams);
  List<SharedCleaner> get cleaners => List.unmodifiable(_cleaners);
  List<SharedReport> get reports => List.unmodifiable(_reports);
  List<SharedAssignment> get assignments => List.unmodifiable(_assignments);
  List<SharedProof> get proofs => List.unmodifiable(_proofs);

  @override
  List<Object?> get props => [
    _areas,
    _teams,
    _cleaners,
    _reports,
    _assignments,
    _proofs,
  ];
}
