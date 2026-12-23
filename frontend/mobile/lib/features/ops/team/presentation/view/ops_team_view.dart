import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_cubit.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_state.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/features/ops/team/presentation/view/widgets/team_content.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_loading_cards.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_load_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OpsTeamView extends StatelessWidget {
  const OpsTeamView({
    required this.repository,
    this.operationsManagerId,
    super.key,
  });
  final SharedAssignmentRepository repository;
  final String? operationsManagerId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey((repository, operationsManagerId)),
    create: (_) {
      final cubit = OpsTeamCubit(
        repository,
        operationsManagerId: operationsManagerId,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!cubit.isClosed) cubit.load();
      });
      return cubit;
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('My Team & Area')),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: BlocBuilder<OpsTeamCubit, OpsTeamState>(
          builder: (context, state) {
            if (state is OpsTeamLoading) {
              return const OpsLoadingCards(
                label: 'Loading team',
                heights: [180, 60, 80, 80],
              );
            }
            if (state is OpsTeamEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No paired team or area available.'),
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
            return TeamContent(state: ready);
          },
        ),
      ),
    ),
  );
}
