import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentStatusBadge extends StatelessWidget {
  const AssignmentStatusBadge({required this.status, super.key});

  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = switch (status) {
      AssignmentStatus.assigned => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      AssignmentStatus.inProgress => (
        const Color(0xFFFFF4E8),
        const Color(0xFFF58220),
        const Color(0xFFB85A0C),
      ),
      AssignmentStatus.pendingReview => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      AssignmentStatus.completed => (
        const Color(0xFFE8F5EA),
        const Color(0xFF2E9B3E),
        const Color(0xFF1E6B2B),
      ),
      AssignmentStatus.cancelled => (
        const Color(0xFFFDECEC),
        const Color(0xFFE5484D),
        const Color(0xFF8A1F17),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.displayLabel,
        style: AppTextStyles.badge.copyWith(color: foreground),
      ),
    );
  }
}
