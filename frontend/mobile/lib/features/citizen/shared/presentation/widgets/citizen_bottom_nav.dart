import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class CitizenBottomNav extends StatelessWidget {
  const CitizenBottomNav({required this.currentPath, super.key});

  final String currentPath;

  static const _tabs = <({String label, String path, String icon})>[
    (
      label: 'Home',
      path: '/citizen/home',
      icon: 'assets/images/figma/citizen_nav_home.svg',
    ),
    (
      label: 'Reports',
      path: '/citizen/reports',
      icon: 'assets/images/figma/citizen_nav_reports.svg',
    ),
    (
      label: 'Tickets',
      path: '/citizen/tickets',
      icon: 'assets/images/figma/citizen_nav_tickets.svg',
    ),
    (
      label: 'Profile',
      path: '/citizen/profile',
      icon: 'assets/images/figma/citizen_nav_profile.svg',
    ),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      constraints: const BoxConstraints(minHeight: 80),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tab in _tabs)
            Expanded(
              child: _CitizenTab(
                label: tab.label,
                icon: tab.icon,
                selected: currentPath == tab.path,
                onTap: currentPath == tab.path
                    ? null
                    : () => context.go(tab.path),
              ),
            ),
        ],
      ),
    ),
  );
}

class _CitizenTab extends StatelessWidget {
  const _CitizenTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.orange : const Color(0xFF8A93A6);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 3,
              child: selected
                  ? Container(
                      width: 26,
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 11),
            SvgPicture.asset(
              icon,
              width: 24,
              height: 24,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                color: color,
                fontSize: 11,
                height: 1,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
