import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'test_session_helper.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('operations tabs preserve the assignments filter', (
    tester,
  ) async {
    final repository = SharedAssignmentRepository(
      SharedAssignmentMockDataSource.seeded(),
    );
    getIt.registerSingleton<SharedAssignmentRepository>(repository);
    addTearDown(() async {
      await getIt.unregister<SharedAssignmentRepository>();
      repository.dispose();
    });
    addTearDown(installTestSessionToken());
    final router = AppRouter.router..go('/ops/dashboard');
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsWidgets);
    await tester.tap(find.text('Assignments'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/ops/assignments');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Assigned'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Team'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/ops/team');
    await tester.tap(find.text('Assignments'));
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Assigned'),
    );
    expect(chip.selected, isTrue);
    expect(find.text('Profile'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
