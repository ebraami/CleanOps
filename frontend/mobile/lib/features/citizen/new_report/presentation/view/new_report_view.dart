import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_cubit.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_location_section.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_photo_section.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_text_fields.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/view/widgets/report_submission_result.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class NewReportView extends StatelessWidget {
  const NewReportView({required this.repository, this.reportId, super.key});

  final CitizenReportsRepository repository;
  final String? reportId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey(reportId),
    create: (_) => NewReportCubit(repository, reportId: reportId),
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
      builder: (context) => AlertDialog(
        title: const Text('Area Not Served Yet'),
        content: const Text(
          'CleanOps does not operate in this area/region yet. Try adjusting the pin or check back soon.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Adjust Location'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    cubit.dismissAreaNotServed();
    if (adjust != true) return;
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
        current.phase == NewReportPhase.areaNotServed ||
        (current.isEditing && current.phase == NewReportPhase.success),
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
        final title = state.isEditing ? 'Edit Report' : 'New Waste Report';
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
                        onRemove: cubit.removePhoto,
                      ),
                      const SizedBox(height: 20),
                      ReportLocationSection(
                        latitude: state.latitude,
                        longitude: state.longitude,
                        areaName: state.areaName,
                        enabled: !state.busy,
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
                      SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.navy,
                            side: const BorderSide(
                              color: AppColors.orange,
                              width: 1.5,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: state.canSubmit ? cubit.submit : null,
                          child: state.phase == NewReportPhase.submitting
                              ? const SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  state.isEditing
                                      ? 'Save Changes'
                                      : 'Submit Report',
                                  style: AppTextStyles.secondaryButton,
                                ),
                        ),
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
