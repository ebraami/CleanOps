import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_photo_viewer.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/task_detail_sections.dart';
import 'package:clean_ops/shared/domain/models/field_enums.dart';
import 'package:clean_ops/shared/domain/models/shared_assignment.dart';
import 'package:clean_ops/shared/domain/models/shared_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';

class CrewStatusPill extends StatelessWidget {
  const CrewStatusPill({required this.status, super.key});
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.wireValue,
        style: GoogleFonts.plusJakartaSans(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class CrewIncidentPhoto extends StatelessWidget {
  const CrewIncidentPhoto({required this.source, super.key});
  final String source;
  @override
  Widget build(BuildContext context) =>
      CrewPhotoViewer(source: source, label: 'BEFORE', height: 190);
}

class CrewTaskLocationCard extends StatelessWidget {
  const CrewTaskLocationCard({
    required this.assignment,
    required this.area,
    this.tileProvider,
    super.key,
  });
  final SharedAssignment assignment;
  final SharedArea? area;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final location = assignment.report.location;
    return CrewSectionCard(
      title: 'Location',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            location.areaName,
            style: crewBodyStyle.copyWith(fontWeight: FontWeight.w700),
          ),
          if (location.addressText?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 3),
            Text(location.addressText!, style: crewBodyStyle),
          ],
          const SizedBox(height: 5),
          Text(
            '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
            style: crewMutedStyle,
          ),
          if (area != null) ...[
            const SizedBox(height: 12),
            CleanOpsMapPreview(
              latitude: location.latitude,
              longitude: location.longitude,
              radiusKm: area!.coverageRadiusKm,
              height: 92,
              tileProvider: tileProvider,
            ),
          ],
        ],
      ),
    );
  }
}

class CrewTaskAiSummary extends StatelessWidget {
  const CrewTaskAiSummary({required this.assignment, super.key});
  final SharedAssignment assignment;
  @override
  Widget build(BuildContext context) {
    final report = assignment.report;
    return CrewSectionCard(
      title: 'AI Summary',
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          CrewInfoTag(label: report.category ?? 'Pending AI'),
          if (report.severityLevel != null)
            CrewInfoTag(label: report.severityLevel!.wireValue),
          if (report.priority != null)
            CrewInfoTag(label: report.priority!.wireValue),
        ],
      ),
    );
  }
}

class CrewTaskInstructionsCard extends StatelessWidget {
  const CrewTaskInstructionsCard({required this.instructions, super.key});
  final String? instructions;
  @override
  Widget build(BuildContext context) => CrewSectionCard(
    title: 'Instructions from Operations',
    child: Text(
      instructions?.trim().isNotEmpty == true
          ? instructions!
          : 'No operation instructions provided.',
      style: crewBodyStyle,
    ),
  );
}

class CrewTaskTimeline extends StatelessWidget {
  const CrewTaskTimeline({required this.assignment, super.key});
  final SharedAssignment assignment;
  @override
  Widget build(BuildContext context) => CrewSectionCard(
    title: 'Timeline',
    child: Column(
      children: [
        CrewTimelineRow(label: 'Assigned', at: assignment.assignedAt),
        if (assignment.startedAt != null)
          CrewTimelineRow(label: 'Started', at: assignment.startedAt!),
        if (assignment.status == AssignmentStatus.assigned &&
            assignment.startedAt == null)
          const CrewTimelineRow(label: 'Started', text: 'Not started yet'),
        if (assignment.completedAt != null)
          CrewTimelineRow(label: 'Completed', at: assignment.completedAt!),
      ],
    ),
  );
}

class CrewReworkBanner extends StatelessWidget {
  const CrewReworkBanner({required this.reason, super.key});
  final String? reason;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.amberFill,
      border: Border.all(color: AppColors.amberStroke),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rework Required',
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.amberTitle,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          reason?.trim().isNotEmpty == true
              ? reason!
              : 'Operations requested another cleanup proof.',
          style: crewBodyStyle,
        ),
      ],
    ),
  );
}
