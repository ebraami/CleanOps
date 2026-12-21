import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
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
    this.locationAccuracyMeters,
    this.locating = false,
    this.locationError,
    this.locationFailureKind,
    this.photoError,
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
  final double? locationAccuracyMeters;
  final bool locating;
  final String? locationError;
  final LocationFailureKind? locationFailureKind;
  final String? photoError;
  final String address;
  final String description;
  final CitizenReport? result;
  final String? error;

  bool get isEditing => reportId != null;
  bool get busy =>
      phase == NewReportPhase.uploading || phase == NewReportPhase.submitting;
  bool get canSubmit =>
      (phase == NewReportPhase.editing || phase == NewReportPhase.failure) &&
      !locating &&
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
    double? locationAccuracyMeters,
    bool clearLocationAccuracy = false,
    bool? locating,
    String? locationError,
    bool clearLocationError = false,
    LocationFailureKind? locationFailureKind,
    String? photoError,
    bool clearPhotoError = false,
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
    locationAccuracyMeters: clearLocationAccuracy
        ? null
        : locationAccuracyMeters ?? this.locationAccuracyMeters,
    locating: locating ?? this.locating,
    locationError: clearLocationError
        ? null
        : locationError ?? this.locationError,
    locationFailureKind: clearLocationError
        ? null
        : locationFailureKind ?? this.locationFailureKind,
    photoError: clearPhotoError ? null : photoError ?? this.photoError,
    address: address ?? this.address,
    description: description ?? this.description,
    result: result ?? this.result,
    error: error,
  );
}
