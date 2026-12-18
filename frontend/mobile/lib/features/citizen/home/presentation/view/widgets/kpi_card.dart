import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class KpiCard extends StatelessWidget {
  const KpiCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.tint,
    super.key,
  });
  final int value;
  final String label;
  final String icon;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 124),
    padding: const EdgeInsets.fromLTRB(11, 11, 8, 10),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: AppColors.shadow, blurRadius: 6, offset: Offset(0, 4)),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: SvgPicture.asset(icon),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value.toString().replaceAllMapped(
              RegExp(r'\B(?=(\d{3})+(?!\d))'),
              (_) => ',',
            ),
            style: AppTextStyles.screenTitle.copyWith(height: 1.2),
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: AppTextStyles.caption.copyWith(height: 1.25)),
      ],
    ),
  );
}

class KpiLoadingCard extends StatelessWidget {
  const KpiLoadingCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 124),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.8),
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Block(width: 32, height: 32),
        SizedBox(height: 13),
        _Block(width: 52, height: 22),
        SizedBox(height: 7),
        _Block(width: double.infinity, height: 10),
      ],
    ),
  );
}

class _Block extends StatelessWidget {
  const _Block({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFE9EDF3),
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );
}
