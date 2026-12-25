import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_header.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class DashboardSummary extends StatelessWidget {
  const DashboardSummary({
    required this.state,
    required this.onFilter,
    required this.onPendingProofs,
    super.key,
  });
  final OpsDashboardReady state;
  final ValueChanged<ReportStatus?> onFilter;
  final VoidCallback onPendingProofs;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        'Open Area Backlog',
        state.openBacklog,
        Icons.layers_outlined,
        false,
        () => onFilter(null),
      ),
      (
        'PENDING_AI Queue',
        state.count(ReportStatus.pendingAi),
        Icons.auto_awesome_outlined,
        false,
        () => onFilter(ReportStatus.pendingAi),
      ),
      (
        'REOPENED Alerts',
        state.count(ReportStatus.reopened),
        Icons.replay_outlined,
        true,
        () => onFilter(ReportStatus.reopened),
      ),
      (
        'Pending Proof Reviews',
        state.pendingProofReviews,
        Icons.fact_check_outlined,
        false,
        onPendingProofs,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardHeader(state: state),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth >= 300
                ? (constraints.maxWidth - 12) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final metric in metrics)
                  SizedBox(
                    width: width,
                    child: DashboardKpiCard(
                      label: metric.$1,
                      count: metric.$2,
                      icon: metric.$3,
                      alert: metric.$4,
                      onTap: metric.$5,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class DashboardKpiCard extends StatelessWidget {
  const DashboardKpiCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.alert,
    required this.onTap,
    super.key,
  });
  final String label;
  final int count;
  final IconData icon;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: DashboardSurface(
        padding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: alert
                      ? AppColors.errorFill
                      : AppColors.orangeBadgeFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: alert ? AppColors.error : AppColors.orange,
                ),
              ),
              const SizedBox(height: 2),
              Text('$count', style: AppTextStyles.screenTitle),
              const SizedBox(height: 2),
              Text(label, style: AppTextStyles.caption),
            ],
          ),
        ),
      ),
    ),
  );
}
