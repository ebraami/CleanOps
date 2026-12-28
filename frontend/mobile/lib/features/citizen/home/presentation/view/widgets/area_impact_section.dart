import 'package:clean_ops/features/citizen/home/data/models/citizen_home_data.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/home_section_label.dart';
import 'package:clean_ops/features/citizen/home/presentation/view/widgets/kpi_card.dart';
import 'package:flutter/material.dart';

class AreaImpactSection extends StatelessWidget {
  const AreaImpactSection({
    required this.data,
    required this.isLoading,
    super.key,
  });
  final CitizenHomeData? data;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      HomeSectionLabel(
        data == null || data!.areaName.trim().isEmpty
            ? 'AREA IMPACT'
            : 'AREA IMPACT · ${data!.areaName.toUpperCase()}',
      ),
      const SizedBox(height: 10),
      if (isLoading)
        const KpiLoadingRow()
      else if (data != null)
        KpiRow(data: data!),
    ],
  );
}

class KpiRow extends StatelessWidget {
  const KpiRow({required this.data, super.key});
  final CitizenHomeData data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final gap = constraints.maxWidth < 350 ? 8.0 : 12.0;
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: KpiCard(
                value: data.totalReports,
                label: 'Total Reports in Area',
                icon: 'assets/images/figma/citizen_kpi_layers.svg',
                tint: const Color(0x1F0B1F3B),
              ),
            ),
            SizedBox(width: gap),
            Expanded(
              child: KpiCard(
                value: data.resolvedCleanups,
                label: 'Resolved Cleanups',
                icon: 'assets/images/figma/citizen_kpi_resolved.svg',
                tint: const Color(0x1F2E9B3E),
              ),
            ),
            SizedBox(width: gap),
            Expanded(
              child: KpiCard(
                value: data.activeCleanups,
                label: 'Active / In-Progress',
                icon: 'assets/images/figma/citizen_kpi_active.svg',
                tint: const Color(0x1FF58220),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class KpiLoadingRow extends StatelessWidget {
  const KpiLoadingRow({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Expanded(child: KpiLoadingCard()),
      SizedBox(width: 12),
      Expanded(child: KpiLoadingCard()),
      SizedBox(width: 12),
      Expanded(child: KpiLoadingCard()),
    ],
  );
}
