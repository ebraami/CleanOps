import 'package:flutter/material.dart';

class OpsFilterBar<T> extends StatelessWidget {
  const OpsFilterBar({
    required this.values,
    required this.selected,
    required this.labelFor,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelFor;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      children: [
        for (final value in values) ...[
          ChoiceChip(
            label: Text(labelFor(value)),
            selected: selected == value,
            onSelected: (_) => onSelected(value),
          ),
          const SizedBox(width: 8),
        ],
      ],
    ),
  );
}
