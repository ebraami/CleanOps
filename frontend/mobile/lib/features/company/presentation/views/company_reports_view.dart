import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/features/company/data/models/company_report.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_reports_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_reports_state.dart';
import 'package:clean_ops/features/company/presentation/views/widgets/navigation/company_bottom_nav.dart';

/// Read-only list of all reports across the company's service areas (Screen 19).
class CompanyReportsView extends StatelessWidget {
  const CompanyReportsView({super.key});

  static const _dashboardRoute = '/company/dashboard';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      body: SafeArea(
        child: BlocBuilder<CompanyReportsCubit, CompanyReportsState>(
          builder: (context, state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CompanyUiTokens.screenHorizontalPadding,
                    CompanyUiTokens.screenTopPadding,
                    CompanyUiTokens.screenHorizontalPadding,
                    12,
                  ),
                  child: _ReportsHeader(
                    totalReports: state.totalReports,
                    resolvedReports: state.resolvedReports,
                    onBack: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(_dashboardRoute);
                      }
                    },
                  ),
                ),
                Expanded(child: _buildBody(context, state)),
                CompanyBottomNav(
                  currentIndex: 0,
                  onTap: (index) => _navigateTab(context, index),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, CompanyReportsState state) {
    final cubit = context.read<CompanyReportsCubit>();

    if ((state.status == CompanyReportsStatus.initial || state.isLoading) &&
        !state.hasReports) {
      return const _ReportsLoadingSkeleton();
    }

    if (state.hasError && !state.hasReports) {
      return _ReportsErrorView(
        message: state.errorMessage ?? 'Could not load company reports.',
        onRetry: cubit.loadReports,
      );
    }

    if (state.status == CompanyReportsStatus.empty || !state.hasReports) {
      return _ReportsEmptyView(onRefresh: cubit.refresh);
    }

    return RefreshIndicator(
      color: CompanyUiTokens.orange,
      onRefresh: cubit.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          CompanyUiTokens.screenHorizontalPadding,
          4,
          CompanyUiTokens.screenHorizontalPadding,
          CompanyUiTokens.screenBottomPadding,
        ),
        children: [
          _ReportsSummaryStrip(
            total: state.totalReports,
            open: state.openReports,
            resolved: state.resolvedReports,
          ),
          const SizedBox(height: 16),
          for (final report in state.reports) ...[
            _CompanyReportCard(
              report: report,
              onTap: () => context.push('/company/reports/${report.id}'),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 4),
          const _ReadOnlyNoticeBanner(),
        ],
      ),
    );
  }

  void _navigateTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/company/dashboard');
        break;
      case 1:
        context.go('/company/profile');
        break;
      case 2:
        context.go('/company/staff');
        break;
      case 3:
        context.go('/company/teams-areas');
        break;
      case 4:
        context.go('/company/tickets');
        break;
    }
  }
}

/// Read-only detail view for a single company report (`/company/reports/:id`).
class CompanyReportDetailView extends StatelessWidget {
  const CompanyReportDetailView({required this.reportId, super.key});

  final String reportId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CompanyUiTokens.background,
      body: SafeArea(
        child: BlocBuilder<CompanyReportsCubit, CompanyReportsState>(
          builder: (context, state) {
            final cubit = context.read<CompanyReportsCubit>();
            final report =
                state.selectedReport ?? _findReport(state.reports, reportId);

            if (state.isLoading && report == null) {
              return const Center(
                child: CircularProgressIndicator(color: CompanyUiTokens.orange),
              );
            }

            if (report == null) {
              return _ReportsErrorView(
                message: state.errorMessage ?? 'Report not found.',
                onRetry: () => cubit.loadReportById(reportId),
                onBack: () => _goBack(context),
              );
            }

            final proof = report.latestProof;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CompanyUiTokens.screenHorizontalPadding,
                    CompanyUiTokens.screenTopPadding,
                    CompanyUiTokens.screenHorizontalPadding,
                    12,
                  ),
                  child: Row(
                    children: [
                      _BackCircleButton(onTap: () => _goBack(context)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Report Details',
                              style: AppTextStyles.screenTitle.copyWith(
                                fontSize: 22,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              report.location.areaName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.subtitle.copyWith(
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _StatusPill.fromReportStatus(report.status),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      CompanyUiTokens.screenHorizontalPadding,
                      4,
                      CompanyUiTokens.screenHorizontalPadding,
                      CompanyUiTokens.screenBottomPadding,
                    ),
                    children: [
                      Text('BEFORE / AFTER', style: AppTextStyles.sectionLabel),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _PhotoPanel(
                              label: 'BEFORE',
                              imageSource: report.beforePhotoUrl,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: proof != null
                                ? _PhotoPanel(
                                    label: 'AFTER',
                                    imageSource: proof.photoUrl,
                                  )
                                : const _NoProofPanel(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _DetailCard(
                        title: 'REPORT OVERVIEW',
                        children: [
                          _DetailRow(
                            label: 'Area',
                            value: report.location.areaName,
                          ),
                          if (report.location.address != null)
                            _DetailRow(
                              label: 'Address',
                              value: report.location.address!,
                            ),
                          _DetailRow(
                            label: 'Reported',
                            value: _formatTimestamp(report.createdAt),
                          ),
                          if (report.resolvedAt != null)
                            _DetailRow(
                              label: 'Resolved',
                              value: _formatTimestamp(report.resolvedAt!),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            report.description?.trim().isNotEmpty == true
                                ? report.description!
                                : 'No description provided.',
                            style: AppTextStyles.inputText.copyWith(
                              color: CompanyUiTokens.secondaryText,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _DetailCard(
                        title: 'AI ASSESSMENT',
                        children: [
                          _DetailRow(
                            label: 'Category',
                            value: report.categoryName ?? 'Pending AI',
                          ),
                          if (report.severityScore != null)
                            _DetailRow(
                              label: 'Severity Score',
                              value:
                                  '${report.severityScore!.toStringAsFixed(1)} / 10',
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (report.severityLevel != null)
                                _StatusPill.fromSeverity(report.severityLevel!),
                              if (report.priority != null)
                                _StatusPill.fromPriority(report.priority!),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _DetailCard(
                        title: 'CLEANUP PROOF',
                        children: proof == null
                            ? [
                                Text(
                                  'NO PROOF YET',
                                  style: AppTextStyles.inputText.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: CompanyUiTokens.secondaryText,
                                  ),
                                ),
                              ]
                            : [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    _StatusPill.fromProofStatus(
                                      proof.reviewStatus,
                                    ),
                                    if (proof.reviewedAt != null)
                                      Text(
                                        'Reviewed ${_formatTimestamp(proof.reviewedAt!)}',
                                        style: AppTextStyles.helperMuted,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  proof.completionNotes?.trim().isNotEmpty ==
                                          true
                                      ? proof.completionNotes!
                                      : 'Completion notes not provided.',
                                  style: AppTextStyles.inputText.copyWith(
                                    color: CompanyUiTokens.secondaryText,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                      ),
                      const SizedBox(height: 20),
                      const _ReadOnlyNoticeBanner(),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  CompanyReport? _findReport(List<CompanyReport> reports, String id) {
    for (final report in reports) {
      if (report.id == id) return report;
    }
    return null;
  }

  void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/company/reports');
    }
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader({
    required this.totalReports,
    required this.resolvedReports,
    required this.onBack,
  });

  final int totalReports;
  final int resolvedReports;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _BackCircleButton(onTap: onBack),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Company Reports',
                style: AppTextStyles.screenTitle.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 2),
              Text(
                '$totalReports reports · $resolvedReports resolved',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.helperMuted.copyWith(fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BackCircleButton extends StatelessWidget {
  const _BackCircleButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CompanyUiTokens.surface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: CompanyUiTokens.border),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: CompanyUiTokens.navy,
          ),
        ),
      ),
    );
  }
}

class _ReportsSummaryStrip extends StatelessWidget {
  const _ReportsSummaryStrip({
    required this.total,
    required this.open,
    required this.resolved,
  });

  final int total;
  final int open;
  final int resolved;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Row(
        children: [
          _SummaryMetric(label: 'Total', value: '$total'),
          _verticalDivider(),
          _SummaryMetric(label: 'Open', value: '$open'),
          _verticalDivider(),
          _SummaryMetric(label: 'Resolved', value: '$resolved'),
        ],
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(width: 1, height: 28, color: CompanyUiTokens.border);
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.inputText.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: CompanyUiTokens.navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.helperMuted),
        ],
      ),
    );
  }
}

class _CompanyReportCard extends StatelessWidget {
  const _CompanyReportCard({required this.report, required this.onTap});

  final CompanyReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final proof = report.latestProof;

    return Material(
      color: CompanyUiTokens.surface,
      borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: CompanyUiTokens.cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.location.areaName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.helperMuted.copyWith(
                            fontWeight: FontWeight.w700,
                            color: CompanyUiTokens.navy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _relativeTime(report.createdAt),
                          style: AppTextStyles.helperMuted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusPill.fromReportStatus(report.status),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                report.categoryName ?? 'Waste Report',
                style: AppTextStyles.inputText.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CompanyUiTokens.navy,
                ),
              ),
              if (report.location.address != null) ...[
                const SizedBox(height: 4),
                Text(
                  report.location.address!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.subtitle.copyWith(fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (report.severityLevel != null)
                    _StatusPill.fromSeverity(report.severityLevel!),
                  if (report.priority != null)
                    _StatusPill.fromPriority(report.priority!),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: CompanyUiTokens.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CompanyUiTokens.border),
                ),
                child: Row(
                  children: [
                    _MiniProofThumbnail(
                      label: 'BEFORE',
                      source: report.beforePhotoUrl,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: proof != null
                          ? Row(
                              children: [
                                _MiniProofThumbnail(
                                  label: 'AFTER',
                                  source: proof.photoUrl,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: _StatusPill.fromProofStatus(
                                      proof.reviewStatus,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'NO PROOF YET',
                              style: AppTextStyles.helperMuted.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: CompanyUiTokens.secondaryText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniProofThumbnail extends StatelessWidget {
  const _MiniProofThumbnail({required this.label, required this.source});

  final String label;
  final String source;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CitizenImage(
            source: source,
            width: 52,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 52,
              height: 40,
              color: CompanyUiTokens.inactiveBackground,
              alignment: Alignment.center,
              child: const Icon(
                Icons.image_outlined,
                size: 18,
                color: CompanyUiTokens.inactiveForeground,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTextStyles.helperMuted.copyWith(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PhotoPanel extends StatelessWidget {
  const _PhotoPanel({required this.label, required this.imageSource});

  final String label;
  final String imageSource;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.sectionLabel.copyWith(fontSize: 10.5),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: CitizenImage(
              source: imageSource,
              width: double.infinity,
              height: 120,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                height: 120,
                color: CompanyUiTokens.inactiveBackground,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.image_outlined,
                  size: 28,
                  color: CompanyUiTokens.inactiveForeground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoProofPanel extends StatelessWidget {
  const _NoProofPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 162,
      padding: const EdgeInsets.all(12),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AFTER',
            style: AppTextStyles.sectionLabel.copyWith(fontSize: 10.5),
          ),
          Expanded(
            child: Center(
              child: Text(
                'NO PROOF YET',
                textAlign: TextAlign.center,
                style: AppTextStyles.helperMuted.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.sectionLabel),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: AppTextStyles.helperMuted.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.inputText.copyWith(
                fontWeight: FontWeight.w600,
                color: CompanyUiTokens.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyNoticeBanner extends StatelessWidget {
  const _ReadOnlyNoticeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: CompanyUiTokens.inactiveBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CompanyUiTokens.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 18,
            color: CompanyUiTokens.inactiveForeground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Company Managers cannot edit reports',
              style: AppTextStyles.helperMuted.copyWith(
                fontWeight: FontWeight.w600,
                color: CompanyUiTokens.inactiveForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  static String _humanize(String raw) {
    if (raw.toUpperCase() == 'PENDING_AI') return 'Pending AI';
    return raw
        .split('_')
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
        .join(' ');
  }

  factory _StatusPill.fromReportStatus(CompanyReportStatus status) {
    switch (status) {
      case CompanyReportStatus.resolved:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.activeBackground,
          foregroundColor: CompanyUiTokens.activeForeground,
        );
      case CompanyReportStatus.cancelled:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.rejectedBackground,
          foregroundColor: CompanyUiTokens.rejectedForeground,
        );
      case CompanyReportStatus.submitted:
      case CompanyReportStatus.analyzed:
      case CompanyReportStatus.pendingAi:
      case CompanyReportStatus.assigned:
      case CompanyReportStatus.inProgress:
      case CompanyReportStatus.pendingReview:
      case CompanyReportStatus.reopened:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.pendingBackground,
          foregroundColor: CompanyUiTokens.pendingForeground,
        );
    }
  }

  factory _StatusPill.fromSeverity(CompanySeverityLevel level) {
    switch (level) {
      case CompanySeverityLevel.critical:
      case CompanySeverityLevel.high:
        return _StatusPill(
          label: _humanize(level.value),
          backgroundColor: CompanyUiTokens.rejectedBackground,
          foregroundColor: CompanyUiTokens.rejectedForeground,
        );
      case CompanySeverityLevel.medium:
        return _StatusPill(
          label: _humanize(level.value),
          backgroundColor: CompanyUiTokens.pendingBackground,
          foregroundColor: CompanyUiTokens.pendingForeground,
        );
      case CompanySeverityLevel.low:
        return _StatusPill(
          label: _humanize(level.value),
          backgroundColor: CompanyUiTokens.activeBackground,
          foregroundColor: CompanyUiTokens.activeForeground,
        );
    }
  }

  factory _StatusPill.fromPriority(CompanyReportPriority priority) {
    return _StatusPill(
      label: _humanize(priority.value),
      backgroundColor: CompanyUiTokens.inactiveBackground,
      foregroundColor: CompanyUiTokens.inactiveForeground,
    );
  }

  factory _StatusPill.fromProofStatus(CompanyProofStatus status) {
    switch (status) {
      case CompanyProofStatus.approved:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.activeBackground,
          foregroundColor: CompanyUiTokens.activeForeground,
        );
      case CompanyProofStatus.rejected:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.rejectedBackground,
          foregroundColor: CompanyUiTokens.rejectedForeground,
        );
      case CompanyProofStatus.pending:
        return _StatusPill(
          label: _humanize(status.value),
          backgroundColor: CompanyUiTokens.pendingBackground,
          foregroundColor: CompanyUiTokens.pendingForeground,
        );
    }
  }

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: AppTextStyles.helperMuted.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: foregroundColor,
        ),
      ),
    );
  }
}

class _ReportsLoadingSkeleton extends StatelessWidget {
  const _ReportsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: CompanyUiTokens.screenHorizontalPadding,
        vertical: 8,
      ),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, _) => Container(
        height: 164,
        decoration: BoxDecoration(
          color: CompanyUiTokens.inactiveBackground,
          borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
          border: Border.all(color: CompanyUiTokens.border),
        ),
      ),
    );
  }
}

class _ReportsEmptyView extends StatelessWidget {
  const _ReportsEmptyView({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: CompanyUiTokens.orange,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          const Icon(
            Icons.assessment_outlined,
            size: 40,
            color: CompanyUiTokens.secondaryText,
          ),
          const SizedBox(height: 12),
          Text(
            'No reports yet',
            textAlign: TextAlign.center,
            style: AppTextStyles.inputText.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: OutlinedButton(
              onPressed: onRefresh,
              child: const Text('Refresh'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportsErrorView extends StatelessWidget {
  const _ReportsErrorView({
    required this.message,
    required this.onRetry,
    this.onBack,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 38,
              color: CompanyUiTokens.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              children: [
                if (onBack != null)
                  OutlinedButton(onPressed: onBack, child: const Text('Back')),
                FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: CompanyUiTokens.orange,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _relativeTime(DateTime dateTime) {
  final diff = DateTime.now().difference(dateTime);
  if (diff.inDays >= 1) {
    return '${diff.inDays}d ago';
  }
  if (diff.inHours >= 1) {
    return '${diff.inHours}h ago';
  }
  if (diff.inMinutes >= 1) {
    return '${diff.inMinutes}m ago';
  }
  return 'Just now';
}

String _formatTimestamp(DateTime dateTime) {
  final local = dateTime.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute';
}
