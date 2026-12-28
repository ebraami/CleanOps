import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_badges.dart';
import 'package:flutter/material.dart';

/// Unified ticket card used across Citizen, Field Crew, Operations Manager,
/// and Company Manager ticket views.
class SharedTicketCard extends StatelessWidget {
  const SharedTicketCard({
    required this.type,
    required this.status,
    required this.subject,
    required this.description,
    required this.timestampLabel,
    this.linkedReportWidget,
    this.linkedReportTitle,
    this.resolutionNote,
    this.footer,
    super.key,
  });

  final TicketType type;
  final TicketStatus status;
  final String subject;
  final String description;
  final String timestampLabel;
  final Widget? linkedReportWidget;
  final String? linkedReportTitle;
  final String? resolutionNote;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.inputBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: AppColors.shadow,
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            SharedTicketTypeBadge(type: type),
            SharedTicketStatusBadge(status: status),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          subject,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.inputText.copyWith(
            color: AppColors.navy,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (description.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            description,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
        if (linkedReportWidget != null) ...[
          const SizedBox(height: 12),
          linkedReportWidget!,
        ] else if (linkedReportTitle != null &&
            linkedReportTitle!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2F8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.link,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    linkedReportTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (resolutionNote != null && resolutionNote!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.successFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.successTitle.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  size: 16,
                  color: AppColors.successTitle,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Resolution: ${resolutionNote!.trim()}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.successTitle,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              Icons.access_time_rounded,
              size: 14,
              color: AppColors.muted,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                timestampLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(color: AppColors.muted),
              ),
            ),
          ],
        ),
        if (footer != null) ...[
          const SizedBox(height: 12),
          footer!,
        ],
      ],
    ),
  );
}
