import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanySetupBanner extends StatelessWidget {
  const CompanySetupBanner({super.key, required this.onGoToTeams});

  final VoidCallback onGoToTeams;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CompanyUiTokens.pendingBackground,
        borderRadius: BorderRadius.circular(CompanyUiTokens.cardRadius),
        border: Border.all(color: const Color(0xFFF5A623)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: CompanyUiTokens.pendingForeground,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Setup Required',
                  style: AppTextStyles.modalTitle.copyWith(
                    color: CompanyUiTokens.pendingForeground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Activate your company by creating a team and defining its service area. '
            'Each team needs an active Operations Manager and at least one active cleaner.',
            style: AppTextStyles.subtitle.copyWith(
              color: CompanyUiTokens.pendingForeground,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onGoToTeams,
              style: OutlinedButton.styleFrom(
                foregroundColor: CompanyUiTokens.navy,
                side: const BorderSide(color: CompanyUiTokens.navy),
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Go to Teams'),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
