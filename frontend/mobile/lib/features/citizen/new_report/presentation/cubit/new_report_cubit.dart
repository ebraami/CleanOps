import 'dart:async';

import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class NewReportCubit extends Cubit<NewReportState> {
  NewReportCubit(
    this._repository, {
    String? reportId,
    LocationService? locationService,
    PhotoPickerService? photoPickerService,
    Future<void> Function()? pause,
  }) : _locationService = locationService,
       _photoPickerService = photoPickerService,
       _pause = pause ?? _defaultPause,
       super(_initialState(_repository, reportId)) {
    if (reportId != null &&
        state.phase == NewReportPhase.notFound &&
        _repository.hasRemote) {
      unawaited(_loadRemoteForEdit(reportId));
    }
  }

  Future<void> _loadRemoteForEdit(String id) async {
    emit(NewReportState(reportId: id, phase: NewReportPhase.uploading));
    try {
      final report = await _repository.fetchReportByIdAsync(id);
      if (isClosed) return;
      if (report == null) {
        emit(NewReportState(reportId: id, phase: NewReportPhase.notFound));
        return;
      }
      if (!report.status.canEdit) {
        emit(NewReportState(reportId: id, phase: NewReportPhase.locked));
        return;
      }
      emit(
        NewReportState(
          reportId: id,
          photo: report.beforePhotoAsset,
          latitude: report.latitude,
          longitude: report.longitude,
          areaName: report.areaName,
          address: report.address,
          description: report.description ?? '',
        ),
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          NewReportState(
            reportId: id,
            phase: NewReportPhase.notFound,
          ),
        );
      }
    }
  }

  final CitizenReportsRepository _repository;
  final LocationService? _locationService;
  final PhotoPickerService? _photoPickerService;
  final Future<void> Function() _pause;
  bool _addressEditedManually = false;
  int _locationRequestVersion = 0;

  bool get hasPhotoPicker => _photoPickerService != null;
  bool get hasLocationService => _locationService != null;

  static Future<void> _defaultPause() =>
      Future<void>.delayed(const Duration(milliseconds: 450));

  static NewReportState _initialState(
    CitizenReportsRepository repository,
    String? id,
  ) {
    if (id == null) return const NewReportState();
    final report = repository.getReportById(id);
    if (report == null) {
      return NewReportState(reportId: id, phase: NewReportPhase.notFound);
    }
    if (!report.status.canEdit) {
      return NewReportState(reportId: id, phase: NewReportPhase.locked);
    }
    return NewReportState(
      reportId: id,
      photo: report.beforePhotoAsset,
      latitude: report.latitude,
      longitude: report.longitude,
      areaName: report.areaName,
      address: report.address,
      description: report.description ?? '',
    );
  }

  bool get _editable =>
      state.phase == NewReportPhase.editing ||
      state.phase == NewReportPhase.failure;

  void setAddress(String value) {
    if (_editable) {
      _addressEditedManually = true;
      emit(state.copyWith(address: value, phase: NewReportPhase.editing));
    }
  }

  void setDescription(String value) {
    if (_editable) {
      emit(state.copyWith(description: value, phase: NewReportPhase.editing));
    }
  }

  Future<void> pickPhoto(PhotoSource source) async {
    final picker = _photoPickerService;
    if (!_editable || picker == null) return;
    emit(
      state.copyWith(
        phase: NewReportPhase.uploading,
        clearPhotoError: true,
      ),
    );
    try {
      final path = await picker.pickPhoto(source);
      if (isClosed) return;
      if (path == null || path.trim().isEmpty) {
        emit(state.copyWith(phase: NewReportPhase.editing));
        return;
      }
      emit(
        state.copyWith(
          photo: path,
          phase: NewReportPhase.editing,
          clearPhotoError: true,
        ),
      );
    } on PhotoPickerFailure catch (failure) {
      if (!isClosed) {
        emit(
          state.copyWith(
            phase: NewReportPhase.editing,
            photoError: failure.message,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            phase: NewReportPhase.editing,
            photoError: 'Could not load the selected photo. Please try again.',
          ),
        );
      }
    }
  }

  Future<void> selectPhoto(String asset) async {
    if (!_editable || asset.trim().isEmpty) return;
    emit(
      state.copyWith(phase: NewReportPhase.uploading, clearPhotoError: true),
    );
    await _pause();
    if (!isClosed) {
      emit(state.copyWith(photo: asset, phase: NewReportPhase.editing));
    }
  }

  void removePhoto() {
    if (_editable) {
      emit(
        state.copyWith(
          clearPhoto: true,
          clearPhotoError: true,
          phase: NewReportPhase.editing,
        ),
      );
    }
  }

  Future<void> detectLocation({bool overwriteAddress = false}) async {
    final service = _locationService;
    if (!_editable || service == null || state.locating) return;
    final version = ++_locationRequestVersion;
    emit(
      state.copyWith(
        locating: true,
        clearLocationError: true,
        phase: NewReportPhase.editing,
      ),
    );
    try {
      final loc = await service.getCurrentLocation();
      if (isClosed || version != _locationRequestVersion) return;
      final shouldFillAddress =
          overwriteAddress ||
          (!_addressEditedManually && state.address.trim().isEmpty);
      final nextAddress = shouldFillAddress && (loc.address?.isNotEmpty ?? false)
          ? loc.address!
          : state.address;
      emit(
        state.copyWith(
          locating: false,
          latitude: loc.latitude,
          longitude: loc.longitude,
          areaName: loc.areaName,
          clearAreaName: loc.areaName == null,
          locationAccuracyMeters: loc.accuracyMeters,
          clearLocationAccuracy: loc.accuracyMeters == null,
          clearLocationError: true,
          address: nextAddress,
          phase: NewReportPhase.editing,
        ),
      );
    } on LocationFailure catch (failure) {
      if (!isClosed && version == _locationRequestVersion) {
        emit(
          state.copyWith(
            locating: false,
            locationError: failure.message,
            locationFailureKind: failure.kind,
          ),
        );
      }
    } catch (_) {
      if (!isClosed && version == _locationRequestVersion) {
        emit(
          state.copyWith(
            locating: false,
            locationError:
                'Could not detect your GPS location. Please try again.',
            locationFailureKind: LocationFailureKind.unavailable,
          ),
        );
      }
    }
  }

  Future<void> openLocationSettings() async {
    final service = _locationService;
    final kind = state.locationFailureKind;
    if (service == null || kind == null) return;
    await service.openSettings(kind);
  }

  bool selectLocation(
    double latitude,
    double longitude, {
    String? areaName,
    String? address,
  }) {
    if (!_editable || !NewReportState.validCoordinates(latitude, longitude)) {
      return false;
    }
    _locationRequestVersion++;
    final unchanged =
        latitude == state.latitude && longitude == state.longitude;
    if (!unchanged) {
      _addressEditedManually = false;
    }
    final hasProvidedAddress = address != null && address.trim().isNotEmpty;
    final nextAddress = unchanged
        ? state.address
        : (hasProvidedAddress ? address.trim() : '');
    emit(
      state.copyWith(
        latitude: latitude,
        longitude: longitude,
        areaName: unchanged ? state.areaName : areaName,
        clearAreaName: !unchanged && areaName == null,
        address: nextAddress,
        clearLocationAccuracy: !unchanged,
        clearLocationError: true,
        phase: NewReportPhase.editing,
      ),
    );
    if (!unchanged && !hasProvidedAddress && _locationService != null) {
      unawaited(_backfillAddress(latitude, longitude));
    }
    return true;
  }

  Future<void> _backfillAddress(double latitude, double longitude) async {
    final geo = await reverseGeocode(latitude, longitude);
    if (isClosed ||
        state.latitude != latitude ||
        state.longitude != longitude ||
        _addressEditedManually) {
      return;
    }
    emit(
      state.copyWith(
        areaName: geo.areaName ?? state.areaName,
        address: (geo.address?.trim().isNotEmpty ?? false)
            ? geo.address!.trim()
            : state.address,
      ),
    );
  }

  Future<({String? areaName, String? address})> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    final service = _locationService;
    if (service == null) return (areaName: null, address: null);
    return service.reverseGeocode(latitude, longitude);
  }

  Future<({double latitude, double longitude, String? areaName, String? address})>
  fetchCurrentPosition() async {
    final service = _locationService;
    if (service == null) {
      throw StateError('Location service is not available.');
    }
    final loc = await service.getCurrentLocation();
    return (
      latitude: loc.latitude,
      longitude: loc.longitude,
      areaName: loc.areaName,
      address: loc.address,
    );
  }

  void dismissAreaNotServed() {
    if (state.phase == NewReportPhase.areaNotServed) {
      emit(state.copyWith(phase: NewReportPhase.editing));
    }
  }

  Future<void> submit() async {
    if (!state.canSubmit) return;
    final form = state;
    emit(form.copyWith(phase: NewReportPhase.submitting));
    if (!_repository.hasRemote) {
      await _pause();
    }
    if (isClosed) return;
    try {
      final description = form.description.trim();
      final result = form.isEditing
          ? await _repository.updateReportAsync(
              form.reportId!,
              address: form.address.trim(),
              description: description,
              beforePhotoAsset: form.photo,
              latitude: form.latitude,
              longitude: form.longitude,
              areaName: form.areaName,
            )
          : await _repository.createReportAsync(
              address: form.address.trim(),
              description: description.isEmpty ? null : description,
              beforePhotoAsset: form.photo!,
              latitude: form.latitude!,
              longitude: form.longitude!,
              areaName: form.areaName,
            );
      if (isClosed) return;
      emit(form.copyWith(phase: NewReportPhase.success, result: result));
    } on AreaNotServedException catch (error) {
      if (isClosed) return;
      emit(
        form.copyWith(
          phase: NewReportPhase.areaNotServed,
          error: error.message,
        ),
      );
    } on DioException catch (error) {
      if (isClosed) return;
      final parsed = ProblemDetailParser.parse(error);
      emit(
        form.copyWith(
          phase: NewReportPhase.failure,
          error: parsed?.detail ?? 'Could not save the report. Please try again.',
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        form.copyWith(
          phase: NewReportPhase.failure,
          error: 'Could not save the report. Please try again.',
        ),
      );
    }
  }
}
