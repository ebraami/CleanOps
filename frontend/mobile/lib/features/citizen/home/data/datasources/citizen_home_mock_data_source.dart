import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';

class CitizenHomeMockDataSource {
  const CitizenHomeMockDataSource({
    this.showEmptyState = false,
    this.failLoad = false,
  });

  final bool showEmptyState;
  final bool failLoad;

  Future<CitizenHomeData> loadHomeData() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (failLoad) throw StateError('Mock home data could not be loaded.');
    return CitizenHomeData(
      fullName: 'Mariam Hassan',
      areaName: 'Nasr City',
      totalReports: showEmptyState ? 0 : 1248,
      resolvedCleanups: showEmptyState ? 0 : 962,
      activeCleanups: showEmptyState ? 0 : 86,
      recentReports: const [],
    );
  }
}
