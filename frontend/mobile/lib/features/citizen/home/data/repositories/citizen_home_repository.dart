import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:dio/dio.dart';

class CitizenHomeRepository {
  const CitizenHomeRepository(
    this._dataSource,
    this._reportsRepository, {
    CitizenRemoteDataSource? remoteDataSource,
    UserRepository? userRepository,
  }) : _remoteDataSource = remoteDataSource,
       _userRepository = userRepository;

  final CitizenHomeMockDataSource _dataSource;
  final CitizenReportsRepository _reportsRepository;
  final CitizenRemoteDataSource? _remoteDataSource;
  final UserRepository? _userRepository;

  Stream<void> get changes => _reportsRepository.changes;

  Future<CitizenHomeData> loadHomeData() async {
    final remote = _remoteDataSource;
    final userRepo = _userRepository;
    if (remote != null && userRepo != null) {
      final results = await Future.wait<Object?>([
        userRepo.getMe(),
        _reportsRepository.refreshFromRemote(notify: false),
        _fetchAreaStatsOrNull(remote),
      ]);
      final user = results[0]! as dynamic;
      final reports = results[1]! as List<CitizenReport>;
      final stats = results[2] as CitizenAreaStatsDto?;

      final nonCancelled = reports
          .where((r) => r.status != CitizenReportStatus.cancelled)
          .toList();
      final resolvedCount = nonCancelled
          .where((r) => r.status == CitizenReportStatus.resolved)
          .length;

      return CitizenHomeData(
        fullName: user.fullName,
        areaName: stats?.areaName ?? nonCancelled.firstOrNull?.areaName ?? '',
        totalReports: stats?.totalReports ?? nonCancelled.length,
        resolvedCleanups: stats?.resolvedReports ?? resolvedCount,
        activeCleanups:
            stats?.activeReports ?? (nonCancelled.length - resolvedCount),
        recentReports: nonCancelled.take(3).toList(),
      );
    }

    final data = await _dataSource.loadHomeData();
    return CitizenHomeData(
      fullName: data.fullName,
      areaName: data.areaName,
      totalReports: data.totalReports,
      resolvedCleanups: data.resolvedCleanups,
      activeCleanups: data.activeCleanups,
      recentReports: _reportsRepository.getReports().take(3).toList(),
    );
  }

  static Future<CitizenAreaStatsDto?> _fetchAreaStatsOrNull(
    CitizenRemoteDataSource remote,
  ) async {
    try {
      return await remote.fetchAreaStats();
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return null;
      }
      rethrow;
    }
  }
}
