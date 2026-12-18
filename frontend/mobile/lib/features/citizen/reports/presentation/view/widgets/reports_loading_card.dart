import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class ReportsLoadingCard extends StatelessWidget {
  const ReportsLoadingCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 132,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Skeleton(width: 80, height: 80, radius: 12),
            const SizedBox(width: 12),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Skeleton(width: 180, height: 14, radius: 6),
                    SizedBox(height: 8),
                    _Skeleton(width: 100, height: 11, radius: 5),
                    SizedBox(height: 11),
                    _Skeleton(width: 92, height: 22, radius: 11),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Row(
          children: [
            Flexible(child: _Skeleton(width: 100, height: 20, radius: 10)),
            SizedBox(width: 6),
            Flexible(child: _Skeleton(width: 70, height: 20, radius: 10)),
            SizedBox(width: 6),
            Flexible(child: _Skeleton(width: 70, height: 20, radius: 10)),
          ],
        ),
      ],
    ),
  );
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE6EBF2),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
