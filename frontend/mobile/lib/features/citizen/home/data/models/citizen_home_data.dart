import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

class CitizenHomeData {
  const CitizenHomeData({
    required this.fullName,
    required this.areaName,
    required this.totalReports,
    required this.resolvedCleanups,
    required this.activeCleanups,
    required this.recentReports,
  });

  final String fullName;
  final String areaName;
  final int totalReports;
  final int resolvedCleanups;
  final int activeCleanups;
  final List<CitizenReport> recentReports;
}
