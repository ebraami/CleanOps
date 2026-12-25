import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

/// Surface used by the dashboard cards and sheets.
class DashboardSurface extends StatelessWidget {
  const DashboardSurface({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.inputBorder),
      boxShadow: const [
        BoxShadow(color: AppColors.shadow, blurRadius: 6, offset: Offset(0, 4)),
      ],
    ),
    padding: padding,
    child: child,
  );
}
