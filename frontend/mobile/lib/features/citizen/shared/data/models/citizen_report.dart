import 'package:clean_ops/features/citizen/shared/data/models/cleanup_proof.dart';

const _unchangedDescription = Object();
const _unchangedAreaName = Object();
const _unchangedCleanupProofs = Object();

enum CitizenReportStatus {
  submitted('SUBMITTED'),
  pendingAi('PENDING_AI'),
  analyzed('ANALYZED'),
  assigned('ASSIGNED'),
  inProgress('IN_PROGRESS'),
  pendingReview('PENDING_REVIEW'),
  resolved('RESOLVED'),
  reopened('REOPENED'),
  cancelled('CANCELLED'),
  unknown('Unknown');

  const CitizenReportStatus(this.label);

  final String label;

  String get displayLabel => switch (this) {
    submitted => 'Submitted',
    pendingAi => 'Analyzing',
    analyzed => 'Analyzed',
    assigned => 'Assigned',
    inProgress => 'In Progress',
    pendingReview => 'Pending Review',
    resolved => 'Resolved',
    reopened => 'Reopened',
    cancelled => 'Cancelled',
    unknown => 'Unknown',
  };

  static CitizenReportStatus fromWireValue(String value) => values.firstWhere(
    (status) => status != unknown && status.label == value,
    orElse: () => unknown,
  );

  bool get canEdit =>
      this == submitted || this == pendingAi || this == analyzed;
}

class CitizenReport {
  const CitizenReport({
    required this.id,
    required this.address,
    required this.createdAt,
    required this.status,
    required this.beforePhotoAsset,
    this.afterPhotoAsset,
    this.cleanupProofs,
    this.areaName,
    this.latitude,
    this.longitude,
    this.description,
    this.categoryName,
    this.severityLevel,
    this.severityScore,
    this.priority,
  });

  final String id;
  final String address;
  final DateTime createdAt;
  final CitizenReportStatus status;
  final String beforePhotoAsset;
  final String? afterPhotoAsset;
  final List<CleanupProof>? cleanupProofs;
  final String? areaName;
  final double? latitude;
  final double? longitude;
  final String? description;
  final String? categoryName;
  final String? severityLevel;
  final double? severityScore;
  final String? priority;

  String get displayTitle {
    if (address.trim().isNotEmpty) return address.trim();
    final area = areaName?.trim();
    return area != null && area.isNotEmpty ? area : 'Pinned location';
  }

  String get createdLabel {
    final now = DateTime.now();
    final elapsed = now.difference(createdAt);
    if (elapsed.isNegative || elapsed.inMinutes < 1) return 'Just now';
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(createdAt.year, createdAt.month, createdAt.day);
    final days = today.difference(date).inDays;
    if (days == 1) {
      final hour = createdAt.hour % 12 == 0 ? 12 : createdAt.hour % 12;
      final minute = createdAt.minute.toString().padLeft(2, '0');
      return 'Yesterday, $hour:$minute ${createdAt.hour < 12 ? 'AM' : 'PM'}';
    }
    if (days > 1) return '$days days ago';
    if (elapsed.inHours > 0) {
      final hours = elapsed.inHours;
      return '$hours ${hours == 1 ? 'hour' : 'hours'} ago';
    }
    return '${elapsed.inMinutes} min ago';
  }

  CitizenReport copyWith({
    String? address,
    Object? areaName = _unchangedAreaName,
    CitizenReportStatus? status,
    String? beforePhotoAsset,
    double? latitude,
    double? longitude,
    Object? description = _unchangedDescription,
    Object? cleanupProofs = _unchangedCleanupProofs,
  }) => CitizenReport(
    id: id,
    address: address ?? this.address,
    createdAt: createdAt,
    status: status ?? this.status,
    beforePhotoAsset: beforePhotoAsset ?? this.beforePhotoAsset,
    afterPhotoAsset: afterPhotoAsset,
    cleanupProofs: identical(cleanupProofs, _unchangedCleanupProofs)
        ? this.cleanupProofs
        : cleanupProofs == null
        ? null
        : List<CleanupProof>.from(cleanupProofs as List),
    areaName: identical(areaName, _unchangedAreaName)
        ? this.areaName
        : areaName as String?,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    description: identical(description, _unchangedDescription)
        ? this.description
        : description as String?,
    categoryName: categoryName,
    severityLevel: severityLevel,
    severityScore: severityScore,
    priority: priority,
  );
}
