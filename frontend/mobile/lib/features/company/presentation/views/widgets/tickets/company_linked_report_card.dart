import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:clean_ops/features/company/data/models/company_ticket.dart';

class CompanyLinkedReportCard extends StatelessWidget {
  const CompanyLinkedReportCard({super.key, required this.ticket});

  final CompanyTicket ticket;

  @override
  Widget build(BuildContext context) {
    if (ticket.reportId == null) {
      return const SizedBox.shrink();
    }

    return InkWell(
      onTap: () => context.push('/company/reports/${ticket.reportId}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFECEFF5)),
      ),
      child: Row(
        children: [
          _ReportImage(imagePath: ticket.reportBeforePhotoUrl),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Linked Report',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF8A94A6),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  ticket.reportAddress ?? 'Report location',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0B1F3B),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _reportStatusLabel(ticket),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFF98A2B3),
            size: 20,
          ),
        ],
      ),
    ),
    );
  }

  String _reportStatusLabel(CompanyTicket ticket) {
    final status = ticket.reportStatus;

    if (status == null) return 'Status unavailable';

    return switch (status.name) {
      'submitted' => 'Submitted',
      'pendingAi' => 'Analyzing',
      'analyzed' => 'Analyzed',
      'assigned' => 'Assigned',
      'inProgress' => 'In Progress',
      'pendingReview' => 'Pending Review',
      'resolved' => 'Resolved',
      'reopened' => 'Reopened',
      'cancelled' => 'Cancelled',
      'pending' => 'Pending',
      _ => status.name,
    };
  }
}

class _ReportImage extends StatelessWidget {
  const _ReportImage({required this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    Widget fallback() {
      return Container(
        color: const Color(0xFFE9EDF3),
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_outlined,
          color: Color(0xFF98A2B3),
          size: 22,
        ),
      );
    }

    if (imagePath == null || imagePath!.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 44, height: 44, child: fallback()),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 44,
        height: 44,
        child: CitizenImage(
          source: imagePath!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback(),
        ),
      ),
    );
  }
}
