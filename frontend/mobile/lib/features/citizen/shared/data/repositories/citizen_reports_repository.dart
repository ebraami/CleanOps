import 'dart:async';

import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';

const _unchangedDescription = Object();
const _unchangedAreaName = Object();

class AreaNotServedException implements Exception {
  const AreaNotServedException();
}

class CitizenReportsRepository {
  CitizenReportsRepository(this._source, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final CitizenReportsMockDataSource _source;
  final DateTime Function() _clock;
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  Stream<void> get changes => _changes.stream;

  List<CitizenReport> getReports() {
    final reports = _source.reports.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(reports);
  }

  CitizenReport? getReportById(String id) => _source.find(id);

  CitizenReport createReport({
    required String address,
    required String beforePhotoAsset,
    required double latitude,
    required double longitude,
    String? description,
    String? areaName,
  }) {
    _validateCoordinates(latitude, longitude);
    _validateServiceArea(latitude, longitude);
    if (beforePhotoAsset.trim().isEmpty) {
      throw ArgumentError.value(beforePhotoAsset, 'beforePhotoAsset');
    }
    String id;
    do {
      id = 'local-report-${_nextId++}';
    } while (_source.find(id) != null);
    final report = CitizenReport(
      id: id,
      address: address,
      createdAt: _clock(),
      status: CitizenReportStatus.submitted,
      beforePhotoAsset: beforePhotoAsset,
      latitude: latitude,
      longitude: longitude,
      description: description,
      areaName: areaName,
    );
    return _save(report);
  }

  CitizenReport updateReport(
    String id, {
    String? address,
    Object? areaName = _unchangedAreaName,
    Object? description = _unchangedDescription,
    String? beforePhotoAsset,
    double? latitude,
    double? longitude,
  }) {
    final report = _requireReport(id);
    if (!report.status.canEdit) throw StateError('Report cannot be edited.');
    _validateCoordinates(
      latitude ?? report.latitude,
      longitude ?? report.longitude,
    );
    _validateServiceArea(
      latitude ?? report.latitude,
      longitude ?? report.longitude,
    );
    if (beforePhotoAsset != null && beforePhotoAsset.trim().isEmpty) {
      throw ArgumentError.value(beforePhotoAsset, 'beforePhotoAsset');
    }
    return _save(
      report.copyWith(
        address: address,
        areaName: identical(areaName, _unchangedAreaName)
            ? report.areaName
            : areaName as String?,
        description: identical(description, _unchangedDescription)
            ? report.description
            : description as String?,
        beforePhotoAsset: beforePhotoAsset,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  CitizenReport deleteReport(String id) {
    final report = _requireReport(id);
    if (!report.status.canEdit) throw StateError('Report cannot be deleted.');
    return _save(report.copyWith(status: CitizenReportStatus.cancelled));
  }

  CitizenReport reopenReport(String id) {
    final report = _requireReport(id);
    if (report.status != CitizenReportStatus.resolved) {
      throw StateError('Only resolved reports can be reopened.');
    }
    return _save(report.copyWith(status: CitizenReportStatus.reopened));
  }

  CitizenReport _requireReport(String id) =>
      _source.find(id) ?? (throw StateError('Report not found: $id'));

  CitizenReport _save(CitizenReport report) {
    _source.save(report);
    _changes.add(null);
    return report;
  }

  void _validateCoordinates(double? latitude, double? longitude) {
    if (latitude != null && (!latitude.isFinite || latitude.abs() > 90)) {
      throw ArgumentError.value(latitude, 'latitude');
    }
    if (longitude != null && (!longitude.isFinite || longitude.abs() > 180)) {
      throw ArgumentError.value(longitude, 'longitude');
    }
  }

  void _validateServiceArea(double? latitude, double? longitude) {
    // Only the existing demo fixture is rejected. Real coverage is server-defined.
    if (latitude != null &&
        longitude != null &&
        _source.isDemoAreaNotServed(latitude, longitude)) {
      throw const AreaNotServedException();
    }
  }

  Future<void> dispose() => _changes.close();
}
