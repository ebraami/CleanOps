import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:flutter/material.dart';

class AdminCard extends StatelessWidget {
  const AdminCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AdminColors.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AdminColors.border),
    ),
    child: child,
  );
}

enum AdminBadgeTone { neutral, success, warning, error, info, orange }

class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.label, this.tone, super.key});

  final String label;
  final AdminBadgeTone? tone;

  static AdminBadgeTone toneFor(String raw) => switch (raw.toUpperCase()) {
    'APPROVED' ||
    'ACTIVE' ||
    'RESOLVED' ||
    'CLOSED' => AdminBadgeTone.success,
    'PENDING' ||
    'PENDING_APPROVAL' ||
    'SETUP MODE' ||
    'IN_REVIEW' => AdminBadgeTone.warning,
    'REJECTED' ||
    'INACTIVE' ||
    'SUSPENDED' ||
    'CANCELLED' => AdminBadgeTone.error,
    'OPEN' || 'PLATFORM_ADMIN' => AdminBadgeTone.info,
    'WITHDRAWN' => AdminBadgeTone.neutral,
    _ => AdminBadgeTone.neutral,
  };

  @override
  Widget build(BuildContext context) {
    final resolved = tone ?? toneFor(label);
    final (bg, fg, border) = switch (resolved) {
      AdminBadgeTone.success => (
        AdminColors.successFill,
        AdminColors.successText,
        AdminColors.success.withValues(alpha: 0.25),
      ),
      AdminBadgeTone.warning => (
        AdminColors.amberFill,
        AdminColors.amberText,
        AdminColors.amberStroke.withValues(alpha: 0.35),
      ),
      AdminBadgeTone.error => (
        AdminColors.errorFill,
        AdminColors.errorText,
        AdminColors.error.withValues(alpha: 0.25),
      ),
      AdminBadgeTone.info => (
        AdminColors.infoFill,
        AdminColors.infoText,
        AdminColors.infoStroke.withValues(alpha: 0.25),
      ),
      AdminBadgeTone.orange => (
        AdminColors.orangeSoft,
        const Color(0xFFB85A0C),
        AdminColors.orange.withValues(alpha: 0.3),
      ),
      AdminBadgeTone.neutral => (
        AdminColors.neutralFill,
        AdminColors.neutralText,
        AdminColors.border,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    required this.title,
    required this.message,
    this.onRetry,
    super.key,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AdminColors.errorFill,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AdminColors.error.withValues(alpha: 0.35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, color: AdminColors.error, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AdminColors.errorText,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                message,
                style: const TextStyle(
                  color: AdminColors.errorText,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        if (onRetry != null) ...[
          const SizedBox(width: 12),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Retry',
              style: TextStyle(color: AdminColors.errorText),
            ),
          ),
        ],
      ],
    ),
  );
}

class WarningCallout extends StatelessWidget {
  const WarningCallout({required this.message, this.title, super.key});

  final String? title;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AdminColors.amberFill,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AdminColors.amberStroke.withValues(alpha: 0.5)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          color: AdminColors.amberStroke,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Text(
                  title!,
                  style: const TextStyle(
                    color: AdminColors.amberText,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                message,
                style: const TextStyle(
                  color: AdminColors.amberText,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width = double.infinity,
    this.height = 16,
    this.radius = 8,
    super.key,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: const Color(0xFFEAEEF4),
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    required this.icon,
    required this.title,
    this.subtitle,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AdminColors.neutralFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AdminColors.textMuted, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AdminColors.navy,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AdminColors.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
