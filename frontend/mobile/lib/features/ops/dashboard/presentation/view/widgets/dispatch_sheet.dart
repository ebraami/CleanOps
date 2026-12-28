import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_cubit.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_surface.dart';
import 'package:clean_ops/features/ops/shared/presentation/utils/report_address.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class DispatchSheet extends StatefulWidget {
  const DispatchSheet({required this.report, super.key});
  final SharedReport report;

  @override
  State<DispatchSheet> createState() => _DispatchSheetState();
}

class _DispatchSheetState extends State<DispatchSheet> {
  final _instructions = TextEditingController();
  SharedTeam? _lastTeam;
  SharedArea? _lastArea;

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<OpsDashboardCubit, OpsDashboardState>(
    builder: (context, state) {
      if (state is OpsDashboardReady) {
        _lastTeam = state.team;
        _lastArea = state.area;
      }
      final team = state is OpsDashboardReady ? state.team : _lastTeam;
      final area = state is OpsDashboardReady ? state.area : _lastArea;
      if (team == null || area == null) {
        return const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Team information is temporarily unavailable.'),
          ),
        );
      }
      final ready = state is OpsDashboardReady;
      final busy = ready && state.action != null;
      final manager = ready
          ? (state.assignments
                    .where((a) => a.teamId == team.id)
                    .firstOrNull
                    ?.operationsManager
                    .fullName ??
                'You')
          : 'You';
      final cleanerCount = team.activeCleanersCount;
      return PopScope(
        canPop: !busy,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              12,
              24,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Dispatch to Team',
                        style: AppTextStyles.modalTitle,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: busy
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Text(
                  'Report: ${reportAddress(widget.report)}',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 12),
                DashboardSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.groups_outlined,
                            color: AppColors.orange,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${area.name} — ${team.name}',
                              style: AppTextStyles.secondaryButton,
                            ),
                          ),
                          Text(
                            'Active',
                            style: AppTextStyles.badge.copyWith(
                              color: AppColors.successTitle,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Ops Manager: $manager',
                        style: AppTextStyles.caption,
                      ),
                      Text(
                        '${area.name}${area.zoneCode == null ? '' : ' · ${area.zoneCode}'}',
                        style: AppTextStyles.caption,
                      ),
                      Text(
                        '$cleanerCount active ${cleanerCount == 1 ? 'cleaner' : 'cleaners'}',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Only your own paired team can receive this dispatch',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _instructions,
                  enabled: ready && !busy,
                  maxLength: 2000,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Instructions (optional)',
                    hintText: 'Add instructions for the crew...',
                    helperText: 'Optional — shown to the crew on the assignment.',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                if (ready &&
                    state.actionError != null &&
                    state.errorAction == OpsDashboardAction.dispatch) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.actionError ==
                                    'This report already has an active assignment.'
                                ? 'Already assigned'
                                : 'Dispatch failed',
                            style: AppTextStyles.secondaryButton.copyWith(
                              color: AppColors.errorTitle,
                            ),
                          ),
                          Text(
                            state.actionError!,
                            style: const TextStyle(color: AppColors.errorTitle),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: AppColors.orange),
                    shape: const StadiumBorder(),
                    backgroundColor: AppColors.surface,
                  ),
                  onPressed: !ready || busy
                      ? null
                      : () async {
                          final success = await context
                              .read<OpsDashboardCubit>()
                              .dispatch(widget.report.id, _instructions.text);
                          if (success && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                  child: Text(busy ? 'Dispatching…' : 'Confirm Dispatch'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
