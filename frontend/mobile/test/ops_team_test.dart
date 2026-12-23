import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_cubit.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_state.dart';
import 'package:clean_ops/features/ops/team/presentation/view/ops_team_view.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _TestRepository extends SharedAssignmentRepository {
  _TestRepository({this.fail = false, this.noCleaners = false})
    : super(SharedAssignmentMockDataSource.seeded());
  bool fail;
  final bool noCleaners;

  @override
  List<SharedTeam> teams() {
    if (fail) throw StateError('Test failure');
    return super.teams();
  }

  @override
  List<SharedCleaner> cleaners({String? teamId}) =>
      noCleaners ? [] : super.cleaners(teamId: teamId);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  _TestRepository repository({bool fail = false, bool noCleaners = false}) {
    final repo = _TestRepository(fail: fail, noCleaners: noCleaners);
    addTearDown(repo.dispose);
    return repo;
  }

  test('loads the paired area and only its team cleaners', () async {
    final repo = repository();
    final cubit = OpsTeamCubit(repo)..load();
    addTearDown(cubit.close);
    final state = cubit.state as OpsTeamReady;
    expect(state.area.teamId, state.team.id);
    expect(state.cleaners, hasLength(3));
    expect(
      state.cleaners.every(
        (cleaner) =>
            cleaner.teamId == state.team.id &&
            cleaner.companyId == state.team.companyId,
      ),
      isTrue,
    );
    expect(state.team.maxMembers, 5);
    final missing = OpsTeamCubit(repo, operationsManagerId: 'missing')..load();
    addTearDown(missing.close);
    expect(missing.state, isA<OpsTeamEmpty>());
  });

  testWidgets('renders area, offline map, cleaners and capacity', (
    tester,
  ) async {
    final repo = repository();
    await tester.pumpWidget(MaterialApp(home: OpsTeamView(repository: repo)));
    expect(find.bySemanticsLabel('Loading team'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Nasr City'), findsOneWidget);
    expect(find.text('Zone · NC-01'), findsOneWidget);
    expect(find.text('Coverage radius · 2.5 km'), findsOneWidget);
    final map = tester.widget<CleanOpsMapPreview>(
      find.byType(CleanOpsMapPreview),
    );
    expect(map.latitude, 30.0567);
    expect(map.longitude, 31.3308);
    expect(map.radiusKm, 2.5);
    expect(map.tileProvider, isNotNull);
    expect(find.text('Team A · Cleaners 3 / 5'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Ahmed Ali'), findsOneWidget);
    expect(find.text('+20 100 111 1111'), findsOneWidget);
    expect(find.text('ACTIVE'), findsWidgets);
  });

  testWidgets('empty cleaners and missing team have distinct states', (
    tester,
  ) async {
    final repo = repository(noCleaners: true);
    await tester.pumpWidget(MaterialApp(home: OpsTeamView(repository: repo)));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('No cleaners in this team.'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: OpsTeamView(repository: repo, operationsManagerId: 'missing'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No paired team or area available.'), findsOneWidget);
  });

  testWidgets('error can be retried without replacing the repository', (
    tester,
  ) async {
    final repo = repository(fail: true);
    await tester.pumpWidget(MaterialApp(home: OpsTeamView(repository: repo)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to load'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Nasr City'), findsOneWidget);
  });

  testWidgets(
    'team content remains reachable with large text on a narrow screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: OpsTeamView(repository: repository()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Ahmed Ali'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ahmed Ali'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
