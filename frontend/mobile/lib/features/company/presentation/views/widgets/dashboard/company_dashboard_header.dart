import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanyDashboardHeader extends StatelessWidget {
  const CompanyDashboardHeader({
    super.key,
    required this.onProfileTap,
    this.title = 'Dashboard',
    this.subtitle = "Here's what's happening with your company.",
  });

  final VoidCallback onProfileTap;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.screenTitle,
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.subtitle,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'My Account',
          child: Material(
            color: CompanyUiTokens.surface,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onProfileTap,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: CompanyUiTokens.border),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.person_outline_rounded,
                  size: 23,
                  color: CompanyUiTokens.navy,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
