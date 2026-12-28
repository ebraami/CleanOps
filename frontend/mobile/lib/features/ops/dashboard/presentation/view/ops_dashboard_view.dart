import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_cubit.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_content.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/view/widgets/dashboard_header.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_loading_cards.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_load_failure.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OpsDashboardView extends StatelessWidget {
  const OpsDashboardView({
    required this.repository,
    this.operationsManagerId,
    super.key,
  });
  final SharedAssignmentRepository repository;
  final String? operationsManagerId;

  static const filters = <ReportStatus?>[
    null,
    ReportStatus.submitted,
    ReportStatus.analyzed,
    ReportStatus.pendingAi,
    ReportStatus.reopened,
    ReportStatus.assigned,
    ReportStatus.inProgress,
    ReportStatus.pendingReview,
    ReportStatus.resolved,
    ReportStatus.cancelled,
  ];

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = OpsDashboardCubit(
        repository,
        operationsManagerId: operationsManagerId,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!cubit.isClosed) cubit.load();
      });
      return cubit;
    },
    child: Scaffold(
      backgroundColor: AppColors.surface,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.surface, AppColors.authGradientBottom],
          ),
        ),
        child: SafeArea(
          child: BlocBuilder<OpsDashboardCubit, OpsDashboardState>(
            builder: (context, state) {
              if (state is OpsDashboardReady) {
                return DashboardContent(state: state, filters: filters);
              }
              return Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DashboardHeader(),
                    ),
                  ),
                  Expanded(
                    child: state is OpsDashboardFailure
                        ? OpsLoadFailure(
                            message: state.message,
                            onRetry: context.read<OpsDashboardCubit>().load,
                          )
                        : const OpsLoadingCards(
                            label: 'Loading dashboard',
                            heights: [100, 100, 90, 90],
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
