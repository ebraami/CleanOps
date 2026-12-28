import 'package:clean_ops/core/widgets/clean_ops_bottom_nav.dart';
import 'package:flutter/material.dart';

class CompanyBottomNav extends StatelessWidget {
  const CompanyBottomNav({
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  static const List<CleanOpsBottomNavItem> _items = [
    CleanOpsBottomNavItem(
      label: 'Dashboard',
      iconAsset: 'assets/images/figma/company_nav_dashboard.svg',
      activeIconAsset: 'assets/images/figma/company_nav_dashboard_active.svg',
      tintSvg: false,
    ),
    CleanOpsBottomNavItem(
      label: 'Company',
      iconAsset: 'assets/images/figma/company_nav_building_inactive.svg',
      activeIconAsset: 'assets/images/figma/company_nav_building.svg',
      tintSvg: false,
    ),
    CleanOpsBottomNavItem(
      label: 'Staff',
      iconAsset: 'assets/images/figma/company_nav_staff.svg',
      activeIconAsset: 'assets/images/figma/company_nav_staff_active.svg',
      tintSvg: false,
    ),
    CleanOpsBottomNavItem(
      label: 'Teams',
      iconAsset: 'assets/images/figma/company_nav_teams.svg',
      activeIconAsset: 'assets/images/figma/company_nav_teams_active.svg',
      tintSvg: false,
    ),
    CleanOpsBottomNavItem(
      label: 'Tickets',
      iconAsset: 'assets/images/figma/company_nav_tickets.svg',
      activeIconAsset: 'assets/images/figma/company_nav_tickets_active.svg',
      tintSvg: false,
    ),
  ];

  @override
  Widget build(BuildContext context) => CleanOpsBottomNav(
    items: _items,
    currentIndex: currentIndex,
    onTap: onTap,
  );
}
