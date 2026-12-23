import 'dart:async';

import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/theme/app_theme.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureDependencies();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const CleanOpsApp());
}

class CleanOpsApp extends StatefulWidget {
  const CleanOpsApp({super.key});

  @override
  State<CleanOpsApp> createState() => _CleanOpsAppState();
}

class _CleanOpsAppState extends State<CleanOpsApp> {
  late final bool _ownsReportsRepository =
      !getIt.isRegistered<CitizenReportsRepository>();
  late final CitizenReportsRepository _reportsRepository =
      getIt.isRegistered<CitizenReportsRepository>()
      ? getIt<CitizenReportsRepository>()
      : CitizenReportsRepository(CitizenReportsMockDataSource.seeded());
  late final CitizenTicketsRepository _ticketsRepository =
      getIt.isRegistered<CitizenTicketsRepository>()
      ? getIt<CitizenTicketsRepository>()
      : CitizenTicketsRepository(CitizenTicketsMockDataSource.seeded());

  @override
  void dispose() {
    if (_ownsReportsRepository) {
      unawaited(_reportsRepository.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(
    providers: [
      RepositoryProvider<CitizenReportsRepository>.value(
        value: _reportsRepository,
      ),
      RepositoryProvider<CitizenTicketsRepository>.value(
        value: _ticketsRepository,
      ),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'CleanOps',
      theme: AppTheme.lightTheme,
      locale: const Locale('en'),
      supportedLocales: const [Locale('en')],
      routerConfig: AppRouter.router,
    ),
  );
}
