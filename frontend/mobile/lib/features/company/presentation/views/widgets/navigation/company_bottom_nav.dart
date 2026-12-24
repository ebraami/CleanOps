import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:clean_ops/core/constants/app_colors.dart';

class CompanyBottomNav extends StatelessWidget {
  const CompanyBottomNav({
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double _height = 80;

  static const List<_CompanyNavItem> _items = [
    _CompanyNavItem(
      label: 'Dashboard',
      activeAsset: 'company_nav_dashboard_active.svg',
      inactiveAsset: 'company_nav_dashboard.svg',
    ),
    _CompanyNavItem(
      label: 'Company',
      activeAsset: 'company_nav_building.svg',
      inactiveAsset: 'company_nav_building_inactive.svg',
    ),
    _CompanyNavItem(
      label: 'Staff',
      activeAsset: 'company_nav_staff_active.svg',
      inactiveAsset: 'company_nav_staff.svg',
    ),
    _CompanyNavItem(
      label: 'Teams',
      activeAsset: 'company_nav_teams_active.svg',
      inactiveAsset: 'company_nav_teams.svg',
    ),
    _CompanyNavItem(
      label: 'Tickets',
      activeAsset: 'company_nav_tickets_active.svg',
      inactiveAsset: 'company_nav_tickets.svg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    assert(currentIndex >= 0 && currentIndex < _items.length);

    return SafeArea(
      top: false,
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: Row(
          children: List.generate(_items.length, (index) {
            final item = _items[index];
            final isSelected = index == currentIndex;

            return Expanded(
              child: _CompanyNavButton(
                item: item,
                isSelected: isSelected,
                onTap: () => onTap(index),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _CompanyNavButton extends StatelessWidget {
  const _CompanyNavButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  final _CompanyNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.orange : const Color(0xFF8A93A6);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 3,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.orange : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 11),
            SvgPicture.asset(
              'assets/images/figma/${isSelected ? item.activeAsset : item.inactiveAsset}',
              width: 24,
              height: 24,
            ),
            const SizedBox(height: 6),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompanyNavItem {
  const _CompanyNavItem({
    required this.label,
    required this.activeAsset,
    required this.inactiveAsset,
  });

  final String label;
  final String activeAsset;
  final String inactiveAsset;
}
