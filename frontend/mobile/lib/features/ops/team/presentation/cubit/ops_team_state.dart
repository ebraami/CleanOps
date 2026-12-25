import 'package:clean_ops/shared/domain/models/shared_models.dart';

sealed class OpsTeamState {
  const OpsTeamState();
}

final class OpsTeamLoading extends OpsTeamState {
  const OpsTeamLoading();
}

final class OpsTeamEmpty extends OpsTeamState {
  const OpsTeamEmpty();
}

final class OpsTeamFailure extends OpsTeamState {
  const OpsTeamFailure(this.message);
  final String message;
}

final class OpsTeamReady extends OpsTeamState {
  const OpsTeamReady({
    required this.team,
    required this.area,
    required this.cleaners,
  });
  final SharedTeam team;
  final SharedArea area;
  final List<SharedCleaner> cleaners;
}
