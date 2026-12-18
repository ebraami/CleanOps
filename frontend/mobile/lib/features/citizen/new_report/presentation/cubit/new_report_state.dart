import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

enum NewReportPhase {
  editing,
  uploading,
  submitting,
  areaNotServed,
  success,
  failure,
  notFound,
  locked,
}

class NewReportState {
  const NewReportState({
    this.phase = NewReportPhase.editing,
    this.reportId,
    this.photo,
    this.latitude,
    this.longitude,
    this.areaName,
    this.address = '',
    this.description = '',
    this.result,
    this.error,
  });

  final NewReportPhase phase;
  final String? reportId;
  final String? photo;
  final double? latitude;
  final double? longitude;
  final String? areaName;
  final String address;
  final String description;
  final CitizenReport? result;
  final String? error;

  bool get isEditing => reportId != null;
  bool get busy =>
      phase == NewReportPhase.uploading || phase == NewReportPhase.submitting;
  bool get canSubmit =>
      (phase == NewReportPhase.editing || phase == NewReportPhase.failure) &&
      (photo?.trim().isNotEmpty ?? false) &&
      validCoordinates(latitude, longitude) &&
      address.length <= 255 &&
      description.length <= 2000;

  static bool validCoordinates(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat.abs() <= 90 &&
      lng.abs() <= 180;

  NewReportState copyWith({
    NewReportPhase? phase,
    String? photo,
    bool clearPhoto = false,
    double? latitude,
    double? longitude,
    String? areaName,
    bool clearAreaName = false,
    String? address,
    String? description,
    CitizenReport? result,
    String? error,
  }) => NewReportState(
    phase: phase ?? this.phase,
    reportId: reportId,
    photo: clearPhoto ? null : photo ?? this.photo,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    areaName: clearAreaName ? null : areaName ?? this.areaName,
    address: address ?? this.address,
    description: description ?? this.description,
    result: result ?? this.result,
    error: error,
  );
}
