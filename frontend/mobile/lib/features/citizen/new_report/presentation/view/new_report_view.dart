import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_cubit.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_location_section.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_photo_section.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_submission_result.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_text_fields.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class NewReportView extends StatelessWidget {
  const NewReportView({
    required this.repository,
    this.reportId,
    this.locationService,
    this.photoPickerService,
    super.key,
  });

  final CitizenReportsRepository repository;
  final String? reportId;
  final LocationService? locationService;
  final PhotoPickerService? photoPickerService;

  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey(reportId),
    create: (_) {
      final cubit = NewReportCubit(
        repository,
        reportId: reportId,
        locationService: locationService,
        photoPickerService: photoPickerService,
      );
      if (reportId == null && locationService != null) {
        // Automatically detect precise GPS right after opening a new report.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!cubit.isClosed) cubit.detectLocation();
        });
      }
      return cubit;
    },
    child: const _ReportContent(),
  );
}

class _ReportContent extends StatelessWidget {
  const _ReportContent();

  Future<void> _handleAreaNotServed(
    BuildContext context,
    NewReportState state,
  ) async {
    final cubit = context.read<NewReportCubit>();
    final adjust = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.modalOverlay,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 326),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppColors.amberFill,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_off_outlined,
                    color: AppColors.amberTitle,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Area Not Served Yet',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.modalTitle,
                ),
                const SizedBox(height: 10),
                Text(
                  state.error ??
                      'CleanOps does not operate in this area yet. Try adjusting the pin or refreshing GPS.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.modalBody,
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Adjust Location',
                  height: 50,
                  onPressed: () => Navigator.pop(dialogContext, true),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    cubit.dismissAreaNotServed();
    if (adjust != true) return;
    if (cubit.hasLocationService) {
      await _openMapPicker(context, cubit, state);
      return;
    }
    final location = await ReportLocationSection.showSelection(
      context,
      latitude: state.latitude,
      longitude: state.longitude,
      areaName: state.areaName,
    );
    if (context.mounted && location != null) {
      cubit.selectLocation(location.lat, location.lng, areaName: location.area);
    }
  }

  Future<void> _openMapPicker(
    BuildContext context,
    NewReportCubit cubit,
    NewReportState state,
  ) async {
    final selection = await CleanOpsMapPicker.show(
      context,
      mode: CleanOpsMapMode.pin,
      initialLatitude: state.latitude ?? 30.0444,
      initialLongitude: state.longitude ?? 31.2357,
      reverseGeocode: cubit.hasLocationService ? cubit.reverseGeocode : null,
      fetchCurrentPosition:
          cubit.hasLocationService ? cubit.fetchCurrentPosition : null,
      title: 'Pick Waste Location',
    );
    if (!context.mounted || selection == null) return;
    cubit.selectLocation(
      selection.latitude,
      selection.longitude,
      areaName: selection.areaName,
      address: selection.address,
    );
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/citizen/home');
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocListener<NewReportCubit, NewReportState>(
    listenWhen: (previous, current) =>
        previous.phase != current.phase &&
        (current.phase == NewReportPhase.areaNotServed ||
            (current.isEditing && current.phase == NewReportPhase.success)),
    listener: (context, state) {
      if (state.phase == NewReportPhase.areaNotServed) {
        _handleAreaNotServed(context, state);
      } else {
        final report = state.result;
        if (report == null ||
            report.id.trim().isEmpty ||
            report.id != state.reportId) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report updated.')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/citizen/reports/${report.id}');
        }
      }
    },
    child: BlocBuilder<NewReportCubit, NewReportState>(
      builder: (context, state) {
        final cubit = context.read<NewReportCubit>();
        final title = state.phase == NewReportPhase.success
            ? (state.isEditing ? 'Changes Saved' : 'Report Submitted')
            : (state.isEditing ? 'Edit Report' : 'New Waste Report');
        return PopScope(
          canPop: !state.busy,
          child: Scaffold(
            backgroundColor: AppColors.authGradientBottom,
            appBar: AppBar(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.navy,
              title: Text(title, style: AppTextStyles.modalTitle),
              leading: BackButton(
                onPressed: state.busy ? null : () => _back(context),
              ),
            ),
            body: SafeArea(
              child: switch (state.phase) {
                NewReportPhase.success => ReportSubmissionResult(
                  report: state.result!,
                  isEditing: state.isEditing,
                  onViewReport: () {
                    final report = state.result;
                    if (report == null || report.id.trim().isEmpty) return;
                    context.pushReplacement('/citizen/reports/${report.id}');
                  },
                  onViewMyReports: () => context.go('/citizen/reports'),
                ),
                NewReportPhase.notFound || NewReportPhase.locked => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.phase == NewReportPhase.notFound
                              ? 'Report not found.'
                              : 'This report can no longer be edited.',
                        ),
                        TextButton(
                          onPressed: () => _back(context),
                          child: const Text('Go Back'),
                        ),
                      ],
                    ),
                  ),
                ),
                _ => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ReportPhotoSection(
                        photo: state.photo,
                        uploading: state.phase == NewReportPhase.uploading,
                        enabled: !state.busy,
                        onSelect: cubit.selectPhoto,
                        onPickSource: cubit.hasPhotoPicker
                            ? cubit.pickPhoto
                            : null,
                        onRemove: cubit.removePhoto,
                        errorMessage: state.photoError,
                      ),
                      const SizedBox(height: 20),
                      ReportLocationSection(
                        latitude: state.latitude,
                        longitude: state.longitude,
                        areaName: state.areaName,
                        accuracyMeters: state.locationAccuracyMeters,
                        locating: state.locating,
                        errorMessage: state.locationError,
                        failureKind: state.locationFailureKind,
                        enabled: !state.busy,
                        showMapPreview: cubit.hasLocationService,
                        onDetectGps: cubit.hasLocationService
                            ? () => cubit.detectLocation(overwriteAddress: true)
                            : null,
                        onPickOnMap: cubit.hasLocationService
                            ? () => _openMapPicker(context, cubit, state)
                            : null,
                        onOpenSettings: cubit.hasLocationService
                            ? cubit.openLocationSettings
                            : null,
                        onSelect: (lat, lng, area) =>
                            cubit.selectLocation(lat, lng, areaName: area),
                      ),
                      const SizedBox(height: 12),
                      ReportTextFields(
                        address: state.address,
                        description: state.description,
                        enabled: !state.busy,
                        onAddressChanged: cubit.setAddress,
                        onDescriptionChanged: cubit.setDescription,
                      ),
                      if (state.error != null) ...[
                        const SizedBox(height: 12),
                        Text(state.error!, style: AppTextStyles.helperError),
                        TextButton(
                          onPressed: cubit.submit,
                          child: const Text('Try Again'),
                        ),
                      ],
                      const SizedBox(height: 20),
                      PrimaryButton(
                        label: state.isEditing
                            ? 'Save Changes'
                            : 'Submit Report',
                        loadingLabel: 'Uploading & Submitting…',
                        isLoading: state.phase == NewReportPhase.submitting,
                        onPressed: state.canSubmit ? cubit.submit : null,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Category, severity and priority are detected automatically by AI.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
              },
            ),
          ),
        );
      },
    ),
  );
}
