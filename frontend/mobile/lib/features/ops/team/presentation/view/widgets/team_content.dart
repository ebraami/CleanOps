import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/team/presentation/cubit/ops_team_state.dart';
import 'package:clean_ops/features/ops/team/presentation/view/widgets/cleaner_card.dart';
import 'package:clean_ops/features/ops/team/presentation/view/widgets/team_area_card.dart';
import 'package:flutter/material.dart';

class TeamContent extends StatelessWidget {
  const TeamContent({required this.state, super.key});

  final OpsTeamReady state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        Text('Paired Area', style: AppTextStyles.sectionLabel),
        TeamAreaCard(area: state.area),
        const SizedBox(height: 20),
        Text(
          '${state.team.name} · Cleaners ${state.cleaners.length} / ${state.team.maxMembers ?? '—'}',
          style: AppTextStyles.secondaryButton,
        ),
        const SizedBox(height: 8),
        if (state.cleaners.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No cleaners in this team.'),
          )
        else
          for (final cleaner in state.cleaners) CleanerCard(cleaner: cleaner),
      ],
    );
  }
}
