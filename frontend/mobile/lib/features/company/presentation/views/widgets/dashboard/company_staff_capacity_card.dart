import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanyStaffCapacityCard extends StatelessWidget {
  const CompanyStaffCapacityCard({
    super.key,
    required this.activeOperationsManagers,
    required this.pendingOperationsManagers,
    required this.maxOperationsManagers,
    required this.activeTeamMembers,
    required this.pendingTeamMembers,
    required this.maxTeamMembers,
  });

  final int activeOperationsManagers;
  final int pendingOperationsManagers;
  final int maxOperationsManagers;

  final int activeTeamMembers;
  final int pendingTeamMembers;
  final int maxTeamMembers;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(CompanyUiTokens.cardPadding),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STAFF CAPACITY · ACTIVE + PENDING / MAX',
            style: AppTextStyles.sectionLabel,
          ),
          const SizedBox(height: 20),
          _CapacityRow(
            title: 'Operations Managers',
            active: activeOperationsManagers,
            pending: pendingOperationsManagers,
            maximum: maxOperationsManagers,
          ),
          const SizedBox(height: 20),
          _CapacityRow(
            title: 'Cleaners (Team Members)',
            active: activeTeamMembers,
            pending: pendingTeamMembers,
            maximum: maxTeamMembers,
          ),
        ],
      ),
    );
  }
}

class _CapacityRow extends StatelessWidget {
  const _CapacityRow({
    required this.title,
    required this.active,
    required this.pending,
    required this.maximum,
  });

  final String title;
  final int active;
  final int pending;
  final int maximum;

  @override
  Widget build(BuildContext context) {
    final occupied = active + pending;
    final progress = maximum <= 0
        ? 0.0
        : (occupied / maximum).clamp(0.0, 1.0).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.inputText.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$occupied / $maximum',
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            backgroundColor: CompanyUiTokens.border,
            valueColor: const AlwaysStoppedAnimation<Color>(
              CompanyUiTokens.orange,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          '$active active · $pending pending',
          style: AppTextStyles.helperMuted,
        ),
      ],
    );
  }
}
