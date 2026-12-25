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
      if (state is! OpsDashboardReady) return const SizedBox.shrink();
      final busy = state.action != null;
      final manager = state.assignments
          .where((a) => a.teamId == state.team.id)
          .firstOrNull
          ?.operationsManager
          .fullName;
      return SafeArea(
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
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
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
                            '${state.area.name} — ${state.team.name}',
                            style: AppTextStyles.secondaryButton,
                          ),
                        ),
                        Text(
                          'ACTIVE',
                          style: AppTextStyles.badge.copyWith(
                            color: AppColors.successTitle,
                          ),
                        ),
                      ],
                    ),
                    if (manager != null)
                      Text(
                        'Ops Manager: $manager',
                        style: AppTextStyles.caption,
                      ),
                    Text(
                      '${state.area.name}${state.area.zoneCode == null ? '' : ' · ${state.area.zoneCode}'}',
                      style: AppTextStyles.caption,
                    ),
                    Text(
                      '${state.team.activeCleanersCount} active cleaners',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text('Only your own paired Team can receive this dispatch'),
              const SizedBox(height: 16),
              TextField(
                controller: _instructions,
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
              if (state.actionError != null &&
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
                              ? 'STATE_CONFLICT'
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
                  minimumSize: const Size.fromHeight(56),
                  side: const BorderSide(color: AppColors.orange),
                  shape: const StadiumBorder(),
                  backgroundColor: AppColors.surface,
                ),
                onPressed: busy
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
              TextButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
