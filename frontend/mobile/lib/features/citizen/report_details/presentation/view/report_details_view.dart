import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/cubit/report_details_cubit.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/cubit/report_details_state.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/cleanup_proof_section.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/original_submission_card.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/report_ai_assessment_card.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/report_status_timeline.dart';
import 'package:clean_ops/features/citizen/report_details/presentation/view/widgets/report_details_confirmation_dialog.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class ReportDetailsView extends StatelessWidget {
  const ReportDetailsView({required this.reportId, super.key});

  final String reportId;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<CitizenReportsRepository>();
    return BlocProvider(
      create: (_) => ReportDetailsCubit(repository, reportId: reportId)..load(),
      child: const _ReportDetailsContent(),
    );
  }
}

class _ReportDetailsContent extends StatelessWidget {
  const _ReportDetailsContent();

  Future<void> _edit(BuildContext context, CitizenReport report) async {
    if (!report.status.canEdit) return;
    await context.push('/citizen/reports/${report.id}/edit');
  }

  Future<void> _delete(BuildContext context, CitizenReport report) async {
    if (!report.status.canEdit) return;
    final cubit = context.read<ReportDetailsCubit>();
    final deleted = await _showConfirmation(
      context,
      cubit: cubit,
      title: 'Delete this report?',
      message:
          'Your report will be cancelled and removed from your list. This only works before a crew is assigned.',
      confirmLabel: 'Delete Report',
      cancelLabel: 'Keep Report',
      action: ReportDetailsAction.deleting,
      onConfirm: cubit.deleteReport,
    );
    if (deleted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report deleted.')),
      );
      final matches = GoRouter.of(
        context,
      ).routerDelegate.currentConfiguration.matches;
      final previousMatch = matches.length > 1
          ? matches[matches.length - 2]
          : null;
      if (context.canPop() &&
          previousMatch?.matchedLocation == '/citizen/reports') {
        context.pop();
      } else {
        context.go('/citizen/reports');
      }
    }
  }

  Future<void> _reopen(BuildContext context, CitizenReport report) async {
    if (report.status != CitizenReportStatus.resolved) return;
    final cubit = context.read<ReportDetailsCubit>();
    await _showConfirmation(
      context,
      cubit: cubit,
      title: 'Reopen Report',
      message: 'Waste still present? Reopen for re-dispatch.',
      confirmLabel: 'Reopen Report',
      cancelLabel: 'Not Now',
      supportingText: 'A field crew will be sent to clean the spot again.',
      action: ReportDetailsAction.reopening,
      onConfirm: cubit.reopenReport,
    );
  }

  Future<bool?> _showConfirmation(
    BuildContext context, {
    required ReportDetailsCubit cubit,
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    String? supportingText,
    required ReportDetailsAction action,
    required Future<bool> Function() onConfirm,
  }) async {
    cubit.clearActionError();
    final result = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.modalOverlay,
      builder: (dialogContext) => BlocProvider.value(
        value: cubit,
        child: BlocBuilder<ReportDetailsCubit, ReportDetailsState>(
          builder: (context, state) => ReportDetailsConfirmationDialog(
            title: title,
            message: message,
            supportingText: supportingText,
            confirmLabel: confirmLabel,
            cancelLabel: cancelLabel,
            isDestructive: action == ReportDetailsAction.deleting,
            isLoading: state.action == action,
            loadingLabel: action == ReportDetailsAction.deleting
                ? 'Deleting…'
                : 'Reopening…',
            errorMessage: state.actionError,
            onConfirm: state.isActionBusy
                ? null
                : () async {
                    final succeeded = await onConfirm();
                    if (succeeded && dialogContext.mounted) {
                      Navigator.of(dialogContext).pop(true);
                    } else if (cubit.state.status ==
                            ReportDetailsStatus.notFound &&
                        dialogContext.mounted) {
                      Navigator.of(dialogContext).pop(false);
                    }
                  },
            onCancel: () => Navigator.of(dialogContext).pop(false),
          ),
        ),
      ),
    );
    if (result != true && !cubit.isClosed) {
      cubit.clearActionError();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReportDetailsCubit, ReportDetailsState>(
        builder: (context, state) {
          final cubit = context.read<ReportDetailsCubit>();
          final report = state.report;
          return Scaffold(
            backgroundColor: AppColors.authGradientBottom,
            appBar: AppBar(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.navy,
              title: Text('Report Details', style: AppTextStyles.modalTitle),
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/citizen/reports');
                  }
                },
              ),
              actions: [
                if (report != null && _showEditDelete(report.status)) ...[
                  IconButton(
                    tooltip: 'Edit Report',
                    onPressed: report.status.canEdit
                        ? () => _edit(context, report)
                        : null,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete Report',
                    onPressed: report.status.canEdit
                        ? () => _delete(context, report)
                        : null,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ],
            ),
            body: _body(context, state, cubit),
          );
        },
      );

  Widget _body(
    BuildContext context,
    ReportDetailsState state,
    ReportDetailsCubit cubit,
  ) {
    final report = state.report;
    if (report == null) {
      return switch (state.status) {
        ReportDetailsStatus.loading => const Center(
          child: CircularProgressIndicator(color: AppColors.orange),
        ),
        ReportDetailsStatus.notFound => _MessageState(
          title: 'Report not found',
          message: state.message ?? 'This report is no longer available.',
          onRetry: null,
        ),
        ReportDetailsStatus.error => _MessageState(
          title: 'Report unavailable',
          message: state.message ?? 'Could not load this report.',
          onRetry: cubit.retry,
        ),
        ReportDetailsStatus.loaded => const SizedBox.shrink(),
      };
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.surface, AppColors.authGradientBottom],
        ),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth < 360 ? 16.0 : 24.0;
            return RefreshIndicator(
              color: AppColors.orange,
              onRefresh: cubit.retry,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(horizontal, 16, horizontal, 30),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.status == ReportDetailsStatus.error) ...[
                        ErrorBanner(
                          title: 'Report refresh failed',
                          message:
                              state.message ?? 'Try refreshing the report.',
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: cubit.retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (state.actionError != null) ...[
                        ErrorBanner(
                          title: 'Action failed',
                          message: state.actionError!,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_isLockedStatus(report.status)) ...[
                        const _InformationBanner(
                          icon: Icons.lock_outline,
                          title: 'Report locked',
                          message:
                              'Editing and deleting close once a crew is assigned.',
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (report.status == CitizenReportStatus.reopened) ...[
                        const _InformationBanner(
                          icon: Icons.refresh,
                          title: 'Reopen requested',
                          message: 'Your report was sent back for re-dispatch.',
                          isWarning: true,
                        ),
                        const SizedBox(height: 14),
                      ],
                      OriginalSubmissionCard(report: report),
                      const SizedBox(height: 14),
                      ReportStatusTimeline(
                        status: report.status,
                        createdAt: report.createdAt,
                      ),
                      const SizedBox(height: 14),
                      ReportAiAssessmentCard(report: report),
                      if (report.cleanupProofs?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 14),
                        CleanupProofSection(proofs: report.cleanupProofs!),
                      ],
                      if (report.status == CitizenReportStatus.resolved) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 54,
                          child: OutlinedButton.icon(
                            onPressed: state.isActionBusy
                                ? null
                                : () => _reopen(context, report),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reopen Report'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFA63A27),
                              side: const BorderSide(
                                color: Color(0xFFF0705A),
                                width: 1.5,
                              ),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            );
          },
        ),
      ),
    );
  }

  static bool _showEditDelete(CitizenReportStatus status) =>
      status.canEdit ||
      status == CitizenReportStatus.assigned ||
      status == CitizenReportStatus.inProgress ||
      status == CitizenReportStatus.pendingReview;

  static bool _isLockedStatus(CitizenReportStatus status) =>
      status == CitizenReportStatus.assigned ||
      status == CitizenReportStatus.inProgress ||
      status == CitizenReportStatus.pendingReview;
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.description_outlined,
            size: 42,
            color: AppColors.muted,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: AppTextStyles.modalTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: AppTextStyles.subtitle,
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    ),
  );
}

class _InformationBanner extends StatelessWidget {
  const _InformationBanner({
    required this.icon,
    required this.title,
    required this.message,
    this.isWarning = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final foreground = isWarning ? const Color(0xFFA63A27) : AppColors.navy;
    final background = isWarning
        ? const Color(0xFFFDEEEA)
        : const Color(0xFFE8F1FD);
    final border = isWarning
        ? const Color(0xFFF0705A)
        : const Color(0xFF3B82F6);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.inputText.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: AppTextStyles.caption.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
