import 'dart:async';
import 'dart:io';

import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/models/area_not_served_exception.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/services.dart';

export 'package:clean_ops/features/citizen/shared/data/models/area_not_served_exception.dart';

const _unchangedDescription = Object();
const _unchangedAreaName = Object();

class CitizenReportsRepository {
  CitizenReportsRepository(
    this._source, {
    DateTime Function()? clock,
    CitizenRemoteDataSource? remoteDataSource,
    Future<Uint8List> Function(String assetPath)? assetLoader,
  }) : _clock = clock ?? DateTime.now,
       _remoteDataSource = remoteDataSource,
       _assetLoader = assetLoader ?? _loadBundledAsset;

  final CitizenReportsMockDataSource _source;
  final DateTime Function() _clock;
  final CitizenRemoteDataSource? _remoteDataSource;
  final Future<Uint8List> Function(String assetPath) _assetLoader;
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  bool get hasRemote => _remoteDataSource != null;

  Stream<void> get changes => _changes.stream;

  void clear({bool notify = true}) {
    _source.clear();
    if (notify && !_changes.isClosed) {
      _changes.add(null);
    }
  }

  List<CitizenReport> getReports() {
    final reports = _source.reports.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(reports);
  }

  CitizenReport? getReportById(String id) => _source.find(id);

  Future<List<CitizenReport>> refreshFromRemote({bool notify = false}) async {
    final remote = _remoteDataSource;
    if (remote == null) return getReports();
    final fetched = await remote.fetchReports();
    _source.replaceAll(fetched);
    if (notify && !_changes.isClosed) {
      _changes.add(null);
    }
    return getReports();
  }

  Future<CitizenReport?> fetchReportByIdAsync(String id) async {
    final remote = _remoteDataSource;
    if (remote == null) return getReportById(id);
    final fetched = await remote.fetchReportById(id);
    _source.save(fetched);
    return fetched;
  }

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

  Future<CitizenReport> createReportAsync({
    required String address,
    required String beforePhotoAsset,
    required double latitude,
    required double longitude,
    String? description,
    String? areaName,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return createReport(
        address: address,
        beforePhotoAsset: beforePhotoAsset,
        latitude: latitude,
        longitude: longitude,
        description: description,
        areaName: areaName,
      );
    }
    _validateCoordinates(latitude, longitude);
    if (beforePhotoAsset.trim().isEmpty) {
      throw ArgumentError.value(beforePhotoAsset, 'beforePhotoAsset');
    }
    final photoUrl = await _resolvePhotoUrl(remote, beforePhotoAsset);
    final created = await remote.createReport(
      latitude: latitude,
      longitude: longitude,
      addressText: address,
      photoUrl: photoUrl,
      description: description,
    );
    return _save(created);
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
            : ((description as String?)?.trim().isEmpty ?? true)
                  ? null
                  : (description as String).trim(),
        beforePhotoAsset: beforePhotoAsset,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  Future<CitizenReport> updateReportAsync(
    String id, {
    String? address,
    Object? areaName = _unchangedAreaName,
    Object? description = _unchangedDescription,
    String? beforePhotoAsset,
    double? latitude,
    double? longitude,
  }) async {
    final remote = _remoteDataSource;
    if (remote == null) {
      return updateReport(
        id,
        address: address,
        areaName: areaName,
        description: description,
        beforePhotoAsset: beforePhotoAsset,
        latitude: latitude,
        longitude: longitude,
      );
    }
    final existing = _source.find(id);
    _validateCoordinates(
      latitude ?? existing?.latitude,
      longitude ?? existing?.longitude,
    );
    if (beforePhotoAsset != null && beforePhotoAsset.trim().isEmpty) {
      throw ArgumentError.value(beforePhotoAsset, 'beforePhotoAsset');
    }
    final photoUrl = beforePhotoAsset == null
        ? null
        : await _resolvePhotoUrl(remote, beforePhotoAsset);
    final updated = await remote.updateReport(
      id,
      latitude: latitude,
      longitude: longitude,
      addressText: address,
      photoUrl: photoUrl,
      description: identical(description, _unchangedDescription)
          ? null
          : description as String?,
    );
    return _save(updated);
  }

  CitizenReport deleteReport(String id) {
    final report = _requireReport(id);
    if (!report.status.canEdit) throw StateError('Report cannot be deleted.');
    return _save(report.copyWith(status: CitizenReportStatus.cancelled));
  }

  Future<CitizenReport> deleteReportAsync(String id) async {
    final remote = _remoteDataSource;
    if (remote == null) return deleteReport(id);
    final cancelled = await remote.cancelReport(id);
    return _save(cancelled);
  }

  CitizenReport reopenReport(String id) {
    final report = _requireReport(id);
    if (report.status != CitizenReportStatus.resolved) {
      throw StateError('Only resolved reports can be reopened.');
    }
    return _save(report.copyWith(status: CitizenReportStatus.reopened));
  }

  Future<CitizenReport> reopenReportAsync(String id) async {
    final remote = _remoteDataSource;
    if (remote == null) return reopenReport(id);
    final reopened = await remote.reopenReport(id);
    return _save(reopened);
  }

  Future<String> _resolvePhotoUrl(
    CitizenRemoteDataSource remote,
    String photoOrAsset,
  ) async {
    final trimmed = photoOrAsset.trim();
    if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
      return trimmed;
    }
    final Uint8List bytes;
    if (trimmed.startsWith('assets/') || trimmed.startsWith('packages/')) {
      bytes = await _assetLoader(trimmed);
    } else {
      bytes = await File(trimmed).readAsBytes();
    }
    final contentType = _contentTypeForPath(trimmed);
    return remote.uploadReportPhotoBytes(bytes, contentType: contentType);
  }

  static Future<Uint8List> _loadBundledAsset(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  static String _contentTypeForPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/png';
  }

  CitizenReport _requireReport(String id) =>
      _source.find(id) ?? (throw StateError('Report not found: $id'));

  CitizenReport _save(CitizenReport report) {
    _source.save(report);
    if (!_changes.isClosed) {
      _changes.add(null);
    }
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
