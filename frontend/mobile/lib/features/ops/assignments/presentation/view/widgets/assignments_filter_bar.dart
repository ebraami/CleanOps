import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentsFilterBar extends StatelessWidget {
  const AssignmentsFilterBar({
    required this.filters,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<AssignmentStatus?> filters;
  final AssignmentStatus? selected;
  final ValueChanged<AssignmentStatus?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(
      children: [
        for (final filter in filters) ...[
          ChoiceChip(
            label: Text(filter?.displayLabel ?? 'All'),
            selected: selected == filter,
            showCheckmark: false,
            onSelected: (_) => onSelected(filter),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected == filter
                  ? Colors.white
                  : AppColors.textSecondary,
            ),
            backgroundColor: Colors.white,
            selectedColor: AppColors.orange,
            side: BorderSide(
              color: selected == filter ? AppColors.orange : AppColors.border,
            ),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 8),
        ],
      ],
    ),
  );
}
