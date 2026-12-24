import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AssignmentLoadingState extends StatelessWidget {
  const AssignmentLoadingState({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading assignments',
    liveRegion: true,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            itemCount: 4,
            itemBuilder: (context, index) => Container(
              height: 124,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE6EBF2),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
