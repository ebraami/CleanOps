import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:clean_ops/features/company/data/models/company_ticket.dart';

class CompanyTicketBadges extends StatelessWidget {
  const CompanyTicketBadges({super.key, required this.ticket});

  final CompanyTicket ticket;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _TicketBadge(
          label: _typeLabel(ticket.type),
          backgroundColor: const Color(0xFFFFF2E8),
          foregroundColor: const Color(0xFFF58220),
        ),
        _TicketBadge(
          label: _statusLabel(ticket.status),
          backgroundColor: const Color(0xFFFFF0E5),
          foregroundColor: const Color(0xFFE87516),
        ),
      ],
    );
  }

  String _typeLabel(CompanyTicketType type) {
    switch (type) {
      case CompanyTicketType.reportIssue:
        return 'Report Issue';
      case CompanyTicketType.generalAppFeedback:
        return 'General Feedback';
    }
  }

  String _statusLabel(CompanyTicketStatus status) {
    switch (status) {
      case CompanyTicketStatus.open:
        return 'Open';
      case CompanyTicketStatus.inProgress:
        return 'In Progress';
      case CompanyTicketStatus.escalated:
        return 'Escalated';
      case CompanyTicketStatus.resolved:
        return 'Resolved';
      case CompanyTicketStatus.closed:
        return 'Closed';
    }
  }
}

class _TicketBadge extends StatelessWidget {
  const _TicketBadge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: foregroundColor,
        ),
      ),
    );
  }
}
