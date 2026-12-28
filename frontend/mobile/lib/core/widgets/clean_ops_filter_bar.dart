import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared pill filter bar with AA-contrast navy selection state.
class CleanOpsFilterBar<T> extends StatelessWidget {
  const CleanOpsFilterBar({
    required this.items,
    required this.selected,
    required this.labelBuilder,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
    super.key,
  });

  final List<T> items;
  final T selected;
  final String Function(T item) labelBuilder;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          ChoiceChip(
            showCheckmark: false,
            label: Text(labelBuilder(items[i])),
            selected: items[i] == selected,
            selectedColor: AppColors.navy,
            backgroundColor: AppColors.surface,
            shape: const StadiumBorder(),
            side: BorderSide(
              color: items[i] == selected ? AppColors.navy : AppColors.border,
            ),
            labelStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: items[i] == selected
                  ? AppColors.white
                  : AppColors.textSecondary,
            ),
            onSelected: (_) => onSelected(items[i]),
          ),
        ],
      ],
    ),
  );
}
