import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanyKpiCard extends StatelessWidget {
  const CompanyKpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.valueColor = CompanyUiTokens.navy,
  });

  final String title;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: CompanyUiTokens.kpiCardHeight),
      padding: const EdgeInsets.all(CompanyUiTokens.cardPadding),
      decoration: CompanyUiTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 18, color: CompanyUiTokens.orange),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: valueColor,
                fontSize: 28,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.helperMuted,
            ),
        ],
      ),
    );
  }
}
