import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:clean_ops/features/company/data/models/company_ticket.dart';

import 'company_linked_report_card.dart';
import 'company_ticket_badges.dart';

class CompanyTicketCard extends StatelessWidget {
  const CompanyTicketCard({
    super.key,
    required this.ticket,
    required this.onResolve,
  });

  final CompanyTicket ticket;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECEFF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1F3B).withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CompanyTicketBadges(ticket: ticket),
          const SizedBox(height: 14),
          Text(
            ticket.subject,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0B1F3B),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            ticket.description,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 1.6,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          if (ticket.reportId != null) ...[
            const SizedBox(height: 14),
            CompanyLinkedReportCard(ticket: ticket),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 15,
                color: Color(0xFF98A2B3),
              ),
              const SizedBox(width: 5),
              Text(
                _escalatedTime(ticket),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF8A94A6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: ticket.canResolve ? onResolve : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF58220),
                disabledBackgroundColor: const Color(0xFFE5E7EB),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              child: Text(
                'Resolve Ticket',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _escalatedTime(CompanyTicket ticket) {
    final date = ticket.escalatedAt ?? ticket.createdAt;
    final difference = DateTime.now().difference(date);

    if (difference.inDays >= 1) {
      final days = difference.inDays;
      return 'Escalated $days ${days == 1 ? 'day' : 'days'} ago';
    }

    if (difference.inHours >= 1) {
      final hours = difference.inHours;
      return 'Escalated $hours ${hours == 1 ? 'hour' : 'hours'} ago';
    }

    if (difference.inMinutes >= 1) {
      final minutes = difference.inMinutes;
      return 'Escalated $minutes ${minutes == 1 ? 'minute' : 'minutes'} ago';
    }

    return 'Escalated just now';
  }
}
