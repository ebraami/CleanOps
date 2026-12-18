import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class NewReportCubit extends Cubit<NewReportState> {
  NewReportCubit(
    this._repository, {
    String? reportId,
    Future<void> Function()? pause,
  }) : _pause = pause ?? _defaultPause,
       super(_initialState(_repository, reportId));

  final CitizenReportsRepository _repository;
  final Future<void> Function() _pause;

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
      emit(state.copyWith(address: value, phase: NewReportPhase.editing));
    }
  }

  void setDescription(String value) {
    if (_editable) {
      emit(state.copyWith(description: value, phase: NewReportPhase.editing));
    }
  }

  Future<void> selectPhoto(String asset) async {
    if (!_editable || asset.trim().isEmpty) return;
    emit(state.copyWith(phase: NewReportPhase.uploading));
    await _pause();
    if (!isClosed) {
      emit(state.copyWith(photo: asset, phase: NewReportPhase.editing));
    }
  }

  void removePhoto() {
    if (_editable) {
      emit(state.copyWith(clearPhoto: true, phase: NewReportPhase.editing));
    }
  }

  bool selectLocation(double latitude, double longitude, {String? areaName}) {
    if (!_editable || !NewReportState.validCoordinates(latitude, longitude)) {
      return false;
    }
    final unchanged =
        latitude == state.latitude && longitude == state.longitude;
    emit(
      state.copyWith(
        latitude: latitude,
        longitude: longitude,
        areaName: unchanged ? state.areaName : areaName,
        clearAreaName: !unchanged && areaName == null,
        phase: NewReportPhase.editing,
      ),
    );
    return true;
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
              description: description.isEmpty ? null : description,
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
      emit(form.copyWith(phase: NewReportPhase.success, result: result));
    } on AreaNotServedException {
      emit(form.copyWith(phase: NewReportPhase.areaNotServed));
    } catch (_) {
      emit(
        form.copyWith(
          phase: NewReportPhase.failure,
          error: 'Could not save the report. Please try again.',
        ),
      );
    }
  }
}
