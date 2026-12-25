import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_cleaner.dart';
import 'package:clean_ops/shared/domain/models/shared_team.dart';

/// A crew context is only created after Auth and Shared Foundation identities
/// match exactly and both the cleaner and team are active.
class CrewContext {
  const CrewContext({
    required this.user,
    required this.cleaner,
    required this.team,
  });

  final CitizenUserModel user;
  final SharedCleaner cleaner;
  final SharedTeam team;

  static CrewContext? resolve(
    CitizenUserModel? user,
    SharedAssignmentRepository repository,
  ) {
    if (user == null ||
        user.role != 'TEAM_MEMBER' ||
        user.accountStatus != 'ACTIVE' ||
        user.id.trim().isEmpty ||
        user.teamId == null ||
        user.teamId!.trim().isEmpty) {
      return null;
    }

    SharedCleaner? cleaner;
    for (final candidate in repository.cleaners()) {
      if (candidate.id == user.id) {
        cleaner = candidate;
        break;
      }
    }
    if (cleaner == null ||
        cleaner.role != 'TEAM_MEMBER' ||
        cleaner.accountStatus != 'ACTIVE' ||
        cleaner.teamId != user.teamId) {
      return null;
    }

    final team = repository.teamById(user.teamId!);
    if (team == null ||
        !team.active ||
        cleaner.companyId != team.companyId ||
        (user.companyId != null && user.companyId != team.companyId)) {
      return null;
    }

    return CrewContext(user: user, cleaner: cleaner, team: team);
  }
}
