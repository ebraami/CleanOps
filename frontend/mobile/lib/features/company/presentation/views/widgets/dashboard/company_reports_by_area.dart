import 'package:clean_ops/features/company/data/models/company_report.dart';
import 'package:clean_ops/features/company/presentation/company_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'package:clean_ops/core/theme/app_text_styles.dart';

class CompanyReportsByArea extends StatelessWidget {
  const CompanyReportsByArea({
    super.key,
    required this.reports,
    this.onAreaTap,
  });

  final List<CompanyReport> reports;
  final ValueChanged<String>? onAreaTap;

  @override
  Widget build(BuildContext context) {
    final areas = _groupReportsByArea(reports);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('REPORTS BY AREA', style: AppTextStyles.sectionLabel),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: CompanyUiTokens.cardDecoration(),
          child: areas.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text('No reports yet', style: AppTextStyles.caption),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < areas.length; i++) ...[
                      _AreaRow(
                        summary: areas[i],
                        onTap: onAreaTap == null
                            ? null
                            : () => onAreaTap!(areas[i].name),
                      ),
                      if (i != areas.length - 1)
                        Divider(height: 1, color: CompanyUiTokens.border),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  List<_AreaSummary> _groupReportsByArea(List<CompanyReport> reports) {
    final grouped = <String, List<CompanyReport>>{};

    for (final report in reports) {
      final areaName = report.location.areaName;
      grouped.putIfAbsent(areaName, () => []).add(report);
    }

    return grouped.entries.map((entry) {
      final areaReports = entry.value;
      final resolved = areaReports.where((report) => report.isResolved).length;

      return _AreaSummary(
        name: entry.key,
        total: areaReports.length,
        resolved: resolved,
        open: areaReports.length - resolved,
      );
    }).toList();
  }
}

class _AreaSummary {
  const _AreaSummary({
    required this.name,
    required this.total,
    required this.resolved,
    required this.open,
  });

  final String name;
  final int total;
  final int resolved;
  final int open;

  double get resolutionRate => total == 0 ? 0 : resolved / total;
}

class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.summary, this.onTap});

  final _AreaSummary summary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = (summary.resolutionRate * 100).round();

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    summary.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.inputText.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${summary.total} total · ${summary.resolved} resolved',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.helperMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$percentage%',
                  style: AppTextStyles.inputText.copyWith(
                    color: CompanyUiTokens.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text('${summary.open} open', style: AppTextStyles.helperMuted),
              ],
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: CompanyUiTokens.secondaryText,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
