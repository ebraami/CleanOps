import 'package:clean_ops/features/citizen/home/data/datasources/citizen_home_mock_data_source.dart';
import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';

class CitizenHomeRepository {
  const CitizenHomeRepository(this._dataSource, this._reportsRepository);

  final CitizenHomeMockDataSource _dataSource;
  final CitizenReportsRepository _reportsRepository;

  Stream<void> get changes => _reportsRepository.changes;

  Future<CitizenHomeData> loadHomeData() async {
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
}
