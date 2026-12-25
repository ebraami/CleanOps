import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_card_style.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:clean_ops/features/ops/assignments/presentation/view/widgets/assignment_status_badge.dart';
import 'package:clean_ops/features/ops/shared/presentation/utils/report_address.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class AssignmentReportSummary extends StatelessWidget {
  const AssignmentReportSummary({
    required this.report,
    required this.status,
    this.zoneCode,
    super.key,
  });

  final SharedReport report;
  final AssignmentStatus status;
  final String? zoneCode;

  @override
  Widget build(BuildContext context) {
    final location = [
      report.location.areaName,
      if (zoneCode?.trim().isNotEmpty == true) zoneCode!,
    ].join(' · ');
    return Card(
      elevation: 3,
      shadowColor: assignmentCardShadow,
      shape: assignmentCardShape,
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CitizenImage(
                source: report.beforePhotoUrl,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reportAddress(report),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.inputText.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 6),
                  AssignmentStatusBadge(status: status),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
