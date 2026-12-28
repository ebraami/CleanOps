import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_cubit.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_state.dart';
import 'package:clean_ops/features/ops/team/presentation/view/widgets/ops_area_tickets_tab.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/features/ops/team/presentation/view/widgets/team_content.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_loading_cards.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_load_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class OpsTeamView extends StatefulWidget {
  const OpsTeamView({
    required this.repository,
    this.operationsManagerId,
    super.key,
  });
  final SharedAssignmentRepository repository;
  final String? operationsManagerId;

  @override
  State<OpsTeamView> createState() => _OpsTeamViewState();
}

class _OpsTeamViewState extends State<OpsTeamView> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    return BlocProvider(
      key: ValueKey((widget.repository, widget.operationsManagerId)),
      create: (_) {
        final cubit = OpsTeamCubit(
          widget.repository,
          operationsManagerId: widget.operationsManagerId,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!cubit.isClosed) cubit.load();
        });
        return cubit;
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('My Team & Area'),
          actions: [
            if (router != null)
              IconButton(
                tooltip: 'Profile',
                onPressed: () => router.go('/ops/profile'),
                icon: const Icon(Icons.person_outline_rounded),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('My Team & Area')),
                      ButtonSegment(value: 1, label: Text('Area Tickets')),
                    ],
                    selected: {_selectedSegment},
                    onSelectionChanged: (sel) =>
                        setState(() => _selectedSegment = sel.first),
                  ),
                ),
              ),
              Expanded(
                child: _selectedSegment == 1
                    ? const OpsAreaTicketsTab()
                    : BlocBuilder<OpsTeamCubit, OpsTeamState>(
                        builder: (context, state) {
                          if (state is OpsTeamLoading) {
                            return const OpsLoadingCards(
                              label: 'Loading team',
                              heights: [180, 60, 80, 80],
                            );
                          }
                          if (state is OpsTeamEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'No paired team or area available.',
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: context
                                          .read<OpsTeamCubit>()
                                          .load,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }
                          if (state is OpsTeamFailure) {
                            return OpsLoadFailure(
                              message: state.message,
                              onRetry: context.read<OpsTeamCubit>().load,
                            );
                          }
                          final ready = state as OpsTeamReady;
                          return RefreshIndicator(
                            color: AppColors.orange,
                            onRefresh: context.read<OpsTeamCubit>().load,
                            child: TeamContent(state: ready),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
