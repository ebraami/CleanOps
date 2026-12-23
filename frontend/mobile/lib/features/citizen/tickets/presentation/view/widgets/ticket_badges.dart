import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:flutter/material.dart';

class TicketStatusBadge extends StatelessWidget {
  const TicketStatusBadge({required this.status, super.key});

  final CitizenTicketStatus status;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = switch (status) {
      CitizenTicketStatus.open => (
        const Color(0xFFE8F1FD),
        const Color(0xFF3B82F6),
        const Color(0xFF1D4E9E),
      ),
      CitizenTicketStatus.inReview => (
        const Color(0xFFFFF4E8),
        const Color(0xFFF58220),
        const Color(0xFFB85A0C),
      ),
      CitizenTicketStatus.escalated => (
        const Color(0xFFFDEEEA),
        const Color(0xFFF0705A),
        const Color(0xFFA63A27),
      ),
      CitizenTicketStatus.resolved => (
        const Color(0xFFE8F5EA),
        const Color(0xFF2E9B3E),
        const Color(0xFF1E6B2B),
      ),
      CitizenTicketStatus.closed || CitizenTicketStatus.cancelled => (
        const Color(0xFFF0F2F5),
        const Color(0xFFA0A7B4),
        const Color(0xFF4B5563),
      ),
    };
    return _TicketBadge(
      label: status.label,
      background: background,
      border: border,
      foreground: foreground,
    );
  }
}

class TicketTypeBadge extends StatelessWidget {
  const TicketTypeBadge({required this.type, super.key});

  final CitizenTicketType type;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = switch (type) {
      CitizenTicketType.reportIssue => (
        const Color(0xFFEEEDFD),
        const Color(0xFF6366F1),
        const Color(0xFF3C3FA8),
      ),
      CitizenTicketType.generalAppFeedback => (
        const Color(0xFFF1EEFB),
        const Color(0xFF8B5CF6),
        const Color(0xFF4B2FA8),
      ),
    };
    return _TicketBadge(
      label: type.label,
      background: background,
      border: border,
      foreground: foreground,
    );
  }
}

class _TicketBadge extends StatelessWidget {
  const _TicketBadge({
    required this.label,
    required this.background,
    required this.border,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color border;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      label,
      softWrap: true,
      style: AppTextStyles.badge.copyWith(color: foreground),
    ),
  );
}
