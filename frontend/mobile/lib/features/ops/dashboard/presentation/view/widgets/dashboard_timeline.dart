import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class DashboardTimeline extends StatelessWidget {
  const DashboardTimeline({
    required this.report,
    required this.assignments,
    super.key,
  });
  final SharedReport report;
  final List<SharedAssignment> assignments;

  @override
  Widget build(BuildContext context) {
    final events = <(DateTime, String)>[(report.createdAt, 'Reported')];
    for (final assignment in assignments.where(
      (item) => item.reportId == report.id,
    )) {
      events.add((assignment.assignedAt, 'Assigned'));
      if (assignment.startedAt != null) {
        events.add((assignment.startedAt!, 'Cleanup started'));
      }
      if (assignment.completedAt != null) {
        events.add((assignment.completedAt!, 'Completed'));
      }
      for (final proof in assignment.proofs) {
        events.add((proof.submittedAt, 'Proof submitted'));
        if (proof.reviewedAt != null) {
          events.add((
            proof.reviewedAt!,
            'Proof ${_humanize(proof.reviewStatus.wireValue).toLowerCase()}',
          ));
        }
      }
    }
    events.sort((a, b) => a.$1.compareTo(b.$1));
    final localizations = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Timeline', style: AppTextStyles.secondaryButton),
        for (final event in events)
          Text(
            '${event.$2} · ${localizations.formatMediumDate(event.$1)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.$1))}',
          ),
        Text(
          report.status == ReportStatus.cancelled
              ? 'Current status · Cancelled'
              : 'Current status · ${_humanize(report.status.wireValue)}',
        ),
      ],
    );
  }

  static String _humanize(String raw) => raw
      .split('_')
      .where((p) => p.isNotEmpty)
      .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
      .join(' ');
}
