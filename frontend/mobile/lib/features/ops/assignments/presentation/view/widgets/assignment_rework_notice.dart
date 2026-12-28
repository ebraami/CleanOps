import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AssignmentReworkNotice extends StatelessWidget {
  const AssignmentReworkNotice({required this.notes, super.key});

  final String? notes;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Card(
      color: AppColors.errorFill,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Rework required · ${notes?.trim().isNotEmpty == true ? notes! : 'See crew task instructions.'}',
          style: const TextStyle(color: AppColors.errorTitle),
        ),
      ),
    ),
  );
}
