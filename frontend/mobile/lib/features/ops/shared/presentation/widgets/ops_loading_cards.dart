import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class OpsLoadingCards extends StatelessWidget {
  const OpsLoadingCards({
    required this.label,
    required this.heights,
    super.key,
  });

  final String label;
  final List<double> heights;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        for (final height in heights)
          Container(
            height: height,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
      ],
    ),
  );
}
