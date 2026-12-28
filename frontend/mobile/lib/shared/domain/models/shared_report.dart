import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_location.dart';
import 'package:equatable/equatable.dart';

const _unchangedCategory = Object();
const _unchangedSeverityLevel = Object();
const _unchangedSeverityScore = Object();
const _unchangedPriority = Object();
const _unchangedDescription = Object();

/// Mirrors the backend `ReportView` plus `Report.createdAt`, both of which
/// are needed by the Ops and Crew report cards.
class SharedReport extends Equatable {
  const SharedReport({
    required this.id,
    required this.status,
    required this.beforePhotoUrl,
    required this.location,
    required this.createdAt,
    this.description,
    this.category,
    this.severityLevel,
    this.severityScore,
    this.priority,
  });

  final String id;
  final ReportStatus status;
  final String beforePhotoUrl;
  final SharedLocation location;
  final DateTime createdAt;
  final String? description;
  final String? category;
  final SeverityLevel? severityLevel;
  final double? severityScore;
  final Priority? priority;

  bool get isFullyAnalyzed =>
      category != null &&
      severityLevel != null &&
      severityScore != null &&
      priority != null;

  SharedReport copyWith({
    String? id,
    ReportStatus? status,
    String? beforePhotoUrl,
    SharedLocation? location,
    DateTime? createdAt,
    Object? category = _unchangedCategory,
    Object? severityLevel = _unchangedSeverityLevel,
    Object? severityScore = _unchangedSeverityScore,
    Object? priority = _unchangedPriority,
    Object? description = _unchangedDescription,
  }) {
    return SharedReport(
      id: id ?? this.id,
      status: status ?? this.status,
      beforePhotoUrl: beforePhotoUrl ?? this.beforePhotoUrl,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      description: identical(description, _unchangedDescription)
          ? this.description
          : description as String?,
      category: identical(category, _unchangedCategory)
          ? this.category
          : category as String?,
      severityLevel: identical(severityLevel, _unchangedSeverityLevel)
          ? this.severityLevel
          : severityLevel as SeverityLevel?,
      severityScore: identical(severityScore, _unchangedSeverityScore)
          ? this.severityScore
          : severityScore as double?,
      priority: identical(priority, _unchangedPriority)
          ? this.priority
          : priority as Priority?,
    );
  }

  @override
  List<Object?> get props => [
    id,
    status,
    beforePhotoUrl,
    location,
    createdAt,
    category,
    severityLevel,
    severityScore,
    priority,
    description,
  ];
}
