import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:flutter/material.dart';

class SharedTicketStatusBadge extends StatelessWidget {
  const SharedTicketStatusBadge({required this.status, super.key});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (status) {
      TicketStatus.open => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      TicketStatus.inReview => (
        const Color(0xFFFFF4E8),
        const Color(0xFFF58220),
        const Color(0xFFA24B05),
      ),
      TicketStatus.escalated => (
        const Color(0xFFFDEEEA),
        const Color(0xFFD9534F),
        const Color(0xFF9A2A1A),
      ),
      TicketStatus.resolved => (
        const Color(0xFFE8F5EA),
        const Color(0xFF2E9B3E),
        const Color(0xFF1E6B2B),
      ),
      TicketStatus.closed || TicketStatus.cancelled => (
        const Color(0xFFF0F2F5),
        const Color(0xFFA0A7B4),
        const Color(0xFF4B5563),
      ),
    };
    return _Pill(label: status.displayLabel, bg: bg, border: border, fg: fg);
  }
}

class SharedTicketTypeBadge extends StatelessWidget {
  const SharedTicketTypeBadge({required this.type, super.key});

  final TicketType type;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (type) {
      TicketType.reportIssue => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      TicketType.generalAppFeedback => (
        const Color(0xFFF1EEFB),
        const Color(0xFF8B5CF6),
        const Color(0xFF4B2FA8),
      ),
    };
    return _Pill(label: type.displayLabel, bg: bg, border: border, fg: fg);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.badge.copyWith(color: fg),
    ),
  );
}
