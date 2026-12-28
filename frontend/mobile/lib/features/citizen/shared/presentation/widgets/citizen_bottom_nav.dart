import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/clean_ops_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class CitizenBottomNav extends StatelessWidget {
  const CitizenBottomNav({required this.currentPath, super.key});

  final String currentPath;

  static const _paths = [
    '/citizen/home',
    '/citizen/reports',
    '/citizen/tickets',
    '/citizen/profile',
  ];

  static const _items = [
    CleanOpsBottomNavItem(
      label: 'Home',
      iconAsset: 'assets/images/figma/citizen_nav_home.svg',
    ),
    CleanOpsBottomNavItem(
      label: 'Reports',
      iconAsset: 'assets/images/figma/citizen_nav_reports.svg',
    ),
    CleanOpsBottomNavItem(
      label: 'Tickets',
      iconAsset: 'assets/images/figma/citizen_nav_tickets.svg',
    ),
    CleanOpsBottomNavItem(
      label: 'Profile',
      iconAsset: 'assets/images/figma/citizen_nav_profile.svg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final idx = _paths.indexOf(currentPath);
    final currentIndex = idx < 0 ? 0 : idx;
    return DecoratedBox(
      decoration: const BoxDecoration(color: AppColors.surface),
      child: CleanOpsBottomNav(
        items: _items,
        currentIndex: currentIndex,
        onTap: (index) {
          if (index != idx) context.go(_paths[index]);
        },
      ),
    );
  }
}
