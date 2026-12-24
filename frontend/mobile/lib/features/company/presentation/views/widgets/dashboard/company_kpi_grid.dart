import 'package:flutter/material.dart';

import 'company_kpi_card.dart';

class CompanyKpiGrid extends StatelessWidget {
  const CompanyKpiGrid({super.key, required this.items});

  final List<CompanyKpiItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 320 ? 1 : 2;
        const spacing = 12.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: 104,
          ),
          itemBuilder: (context, index) {
            final item = items[index];

            return CompanyKpiCard(
              title: item.title,
              value: item.value,
              icon: item.icon,
              subtitle: item.subtitle,
              valueColor: item.valueColor,
            );
          },
        );
      },
    );
  }
}

class CompanyKpiItem {
  const CompanyKpiItem({
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.valueColor = const Color(0xFF0B1F3B),
  });

  final String title;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color valueColor;
}
