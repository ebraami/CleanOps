import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:flutter/material.dart';

class DashboardBadge extends StatelessWidget {
  const DashboardBadge({
    required this.label,
    required this.foreground,
    required this.background,
    required this.border,
    this.dot = false,
    super.key,
  });

  factory DashboardBadge.status(ReportStatus status) {
    final (background, border, foreground) = switch (status) {
      ReportStatus.pendingAi => (
        const Color(0xFFFFF4E0),
        const Color(0xFFF5A623),
        const Color(0xFF7A4A00),
      ),
      ReportStatus.reopened || ReportStatus.cancelled => (
        const Color(0xFFFDEEEA),
        const Color(0xFFF0705A),
        const Color(0xFF9D291D),
      ),
      ReportStatus.resolved => (
        AppColors.successFill,
        AppColors.success,
        AppColors.successTitle,
      ),
      ReportStatus.inProgress => (
        AppColors.orangeBadgeFill,
        AppColors.orange,
        AppColors.orangeBadgeText,
      ),
      _ => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4ED8),
      ),
    };
    return DashboardBadge(
      label: status.displayLabel,
      foreground: foreground,
      background: background,
      border: border,
    );
  }

  factory DashboardBadge.severity(SeverityLevel level, double score) {
    final tone = switch (level) {
      SeverityLevel.low => _BadgeTone.green,
      SeverityLevel.medium => _BadgeTone.amber,
      SeverityLevel.high => _BadgeTone.orange,
      SeverityLevel.critical => _BadgeTone.red,
    };
    return DashboardBadge._toned('${level.displayLabel} · ${score.toStringAsFixed(1)}', tone, dot: true);
  }

  factory DashboardBadge.priority(Priority priority) {
    final tone = switch (priority) {
      Priority.low => _BadgeTone.green,
      Priority.normal => _BadgeTone.blue,
      Priority.high => _BadgeTone.orange,
      Priority.urgent => _BadgeTone.red,
    };
    return DashboardBadge._toned(priority.displayLabel, tone);
  }

  factory DashboardBadge._toned(String label, _BadgeTone tone, {bool dot = false}) {
    final (background, border, foreground) = switch (tone) {
      _BadgeTone.green => (AppColors.successFill, AppColors.success, AppColors.successTitle),
      _BadgeTone.amber => (AppColors.amberFill, AppColors.amberStroke, AppColors.amberTitle),
      _BadgeTone.orange => (AppColors.orangeBadgeFill, AppColors.orange, AppColors.orangeBadgeText),
      _BadgeTone.red => (AppColors.errorFill, AppColors.error, AppColors.errorTitle),
      _BadgeTone.blue => (const Color(0xFFE8F1FD), const Color(0xFF3B82F6), const Color(0xFF1D4ED8)),
    };
    return DashboardBadge(label: label, foreground: foreground, background: background, border: border, dot: dot);
  }

  final String label;
  final Color foreground;
  final Color background;
  final Color border;
  final bool dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dot) ...[
          Icon(Icons.circle, size: 6, color: border),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            label,
            style: AppTextStyles.badge.copyWith(color: foreground),
          ),
        ),
      ],
    ),
  );
}

enum _BadgeTone { green, amber, orange, red, blue }
