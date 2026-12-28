import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CrewTaskFilterBar extends StatelessWidget {
  const CrewTaskFilterBar({
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final AssignmentStatus? selected;
  final ValueChanged<AssignmentStatus?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        _FilterChip(
          label: 'All',
          selected: selected == null,
          onTap: () => onSelected(null),
        ),
        for (final status in AssignmentStatus.values)
          _FilterChip(
            label: status.displayLabel,
            selected: selected == status,
            onTap: () => onSelected(status),
          ),
      ],
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: GoogleFonts.plusJakartaSans(
        color: selected ? Colors.white : AppColors.navy,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: AppColors.navy,
      side: BorderSide(color: selected ? AppColors.navy : AppColors.border),
      visualDensity: VisualDensity.compact,
    ),
  );
}

class CrewTaskEmptyState extends StatelessWidget {
  const CrewTaskEmptyState({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 46, horizontal: 18),
    child: Column(
      children: [
        const Icon(
          Icons.cleaning_services_outlined,
          color: AppColors.orange,
          size: 42,
        ),
        const SizedBox(height: 14),
        Text(
          'No cleanup assignments in your queue right now.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class CrewTaskLoading extends StatelessWidget {
  const CrewTaskLoading({super.key});
  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 16),
      const Row(
        children: [
          Expanded(child: _Skeleton(height: 96)),
          SizedBox(width: 9),
          Expanded(child: _Skeleton(height: 96)),
          SizedBox(width: 9),
          Expanded(child: _Skeleton(height: 96)),
        ],
      ),
      const SizedBox(height: 24),
      for (var i = 0; i < 3; i++) ...[
        const _Skeleton(height: 128),
        if (i < 2) const SizedBox(height: 12),
      ],
    ],
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.height});
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE9EDF3),
      borderRadius: BorderRadius.circular(16),
    ),
  );
}
