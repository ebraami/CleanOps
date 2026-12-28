import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_assignment.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CrewTaskCard extends StatelessWidget {
  const CrewTaskCard({
    required this.assignment,
    required this.onTap,
    super.key,
  });

  final SharedAssignment assignment;
  final VoidCallback onTap;

  DateTime get _relevantTime {
    if (assignment.status == AssignmentStatus.completed &&
        assignment.completedAt != null) {
      return assignment.completedAt!;
    }
    if (assignment.status == AssignmentStatus.pendingReview &&
        assignment.proofs.isNotEmpty) {
      // Proofs are sorted newest-first (#156).
      return assignment.proofs.first.submittedAt;
    }
    return assignment.assignedAt;
  }

  String _timePrefix() => switch (assignment.status) {
    AssignmentStatus.pendingReview => 'Submitted',
    AssignmentStatus.completed => 'Completed',
    AssignmentStatus.cancelled => 'Cancelled',
    _ => 'Assigned',
  };

  String _timeLabel(DateTime value) {
    final prefix = _timePrefix();
    final difference = DateTime.now().difference(value);
    if (difference.isNegative) return '$prefix just now';
    if (difference.inDays > 0) return '$prefix ${difference.inDays}d ago';
    if (difference.inHours > 0) return '$prefix ${difference.inHours}h ago';
    if (difference.inMinutes > 0) return '$prefix ${difference.inMinutes}m ago';
    return '$prefix just now';
  }

  @override
  Widget build(BuildContext context) {
    final report = assignment.report;
    final location = report.location;
    final metadata = <String>[
      report.category ?? 'Pending AI',
      if (report.severityLevel != null) report.severityLevel!.displayLabel,
      if (report.priority != null) report.priority!.displayLabel,
    ];

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CitizenImage(
                  source: report.beforePhotoUrl,
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const _ImageFallback(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            location.addressText ?? location.areaName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _StatusPill(status: assignment.status),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final item in metadata)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2F8),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              item,
                              style: GoogleFonts.plusJakartaSans(
                                color: AppColors.navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (assignment.instructions?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: 7),
                      Text(
                        assignment.instructions!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.bodyText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 7),
                    Text(
                      _timeLabel(_relevantTime),
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.muted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      AssignmentStatus.assigned => AppColors.orange,
      AssignmentStatus.inProgress => const Color(0xFF1867C0),
      AssignmentStatus.pendingReview => const Color(0xFF9A6500),
      AssignmentStatus.completed => AppColors.success,
      AssignmentStatus.cancelled => AppColors.error,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.displayLabel,
        style: GoogleFonts.plusJakartaSans(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback();
  @override
  Widget build(BuildContext context) => Container(
    width: 72,
    height: 72,
    color: const Color(0xFFE9EDF3),
    alignment: Alignment.center,
    child: const Icon(
      Icons.image_not_supported_outlined,
      color: AppColors.muted,
    ),
  );
}
