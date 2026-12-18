import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

class CitizenReportsMockDataSource {
  // Existing demo preset only. This is not a geographic boundary.
  static const demoUnservedLatitude = 31.2001;
  static const demoUnservedLongitude = 29.9187;

  bool isDemoAreaNotServed(double latitude, double longitude) =>
      latitude == demoUnservedLatitude && longitude == demoUnservedLongitude;

  CitizenReportsMockDataSource({
    required Iterable<CitizenReport> initialReports,
  }) : _reports = {for (final report in initialReports) report.id: report};

  factory CitizenReportsMockDataSource.seeded({DateTime? now}) {
    final date = now ?? DateTime.now();
    return CitizenReportsMockDataSource(
      initialReports: [
        CitizenReport(
          id: 'report-nasr-road',
          address: 'Al-Nasr Rd, near school gate',
          createdAt: date.subtract(const Duration(hours: 2)),
          status: CitizenReportStatus.analyzed,
          beforePhotoAsset: 'assets/images/figma/citizen_report_nasr.png',
          areaName: 'Nasr City',
          latitude: 30.0567,
          longitude: 31.3308,
          categoryName: 'Organic/Trash',
        ),
        CitizenReport(
          id: 'report-makram-ebeid',
          address: 'Makram Ebeid St, Block 7',
          createdAt: DateTime(date.year, date.month, date.day - 1, 18, 40),
          status: CitizenReportStatus.inProgress,
          beforePhotoAsset: 'assets/images/figma/citizen_report_makram.png',
          areaName: 'Nasr City',
          latitude: 30.0612,
          longitude: 31.3482,
          categoryName: 'Paper/Cardboard',
        ),
        CitizenReport(
          id: 'report-tahrir-side-street',
          address: 'El-Tahrir Side Street',
          createdAt: date.subtract(const Duration(days: 3)),
          status: CitizenReportStatus.resolved,
          beforePhotoAsset: 'assets/images/figma/citizen_report_tahrir.png',
          afterPhotoAsset: 'assets/images/figma/citizen_report_tahrir.png',
          // Demonstration fixture only; this is not a real cleanup review.
          cleanupProofs: [
            CleanupProof(
              completionNotes:
                  'Demo: area cleaned and bin emptied; surrounding litter collected.',
              reviewStatus: CleanupProofReviewStatus.approved,
              reviewedAt: DateTime(2026, 12, 12, 17, 20),
            ),
          ],
          areaName: 'Nasr City',
          latitude: 30.0488,
          longitude: 31.2405,
          categoryName: 'Plastic',
        ),
      ],
    );
  }

  final Map<String, CitizenReport> _reports;

  List<CitizenReport> get reports => List.unmodifiable(_reports.values);

  CitizenReport? find(String id) => _reports[id];

  void save(CitizenReport report) => _reports[report.id] = report;

  void replaceAll(Iterable<CitizenReport> reports) {
    _reports
      ..clear()
      ..addEntries(reports.map((report) => MapEntry(report.id, report)));
  }

  void clear() => _reports.clear();
}
