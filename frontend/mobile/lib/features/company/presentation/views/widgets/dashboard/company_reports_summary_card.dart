import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanyReportsSummaryCard extends StatelessWidget {
  const CompanyReportsSummaryCard({
    super.key,
    required this.totalReports,
    required this.resolvedReports,
    required this.onTap,
  });

  final int totalReports;
  final int resolvedReports;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CompanyUiTokens.surface,
      borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
            border: Border.all(color: CompanyUiTokens.border),
            boxShadow: CompanyUiTokens.cardShadow,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.assessment_outlined,
                color: CompanyUiTokens.orange,
                size: 23,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Company Reports',
                      style: AppTextStyles.inputText.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$totalReports reports · $resolvedReports resolved',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.helperMuted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: CompanyUiTokens.secondaryText,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
