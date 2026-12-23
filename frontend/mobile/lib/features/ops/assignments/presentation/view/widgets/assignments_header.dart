import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentsHeader extends StatelessWidget {
  const AssignmentsHeader({required this.team, this.area, super.key});

  final SharedTeam? team;
  final SharedArea? area;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (area?.name.trim().isNotEmpty == true) area!.name,
      if (team?.name.trim().isNotEmpty == true) team!.name,
    ].join(' — ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Assignments', style: AppTextStyles.screenTitle),
          const SizedBox(height: 2),
          Text(
            details.isEmpty ? 'Your team assignments' : details,
            style: AppTextStyles.caption.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
