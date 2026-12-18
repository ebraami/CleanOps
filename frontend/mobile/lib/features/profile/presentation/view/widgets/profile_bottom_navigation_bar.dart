import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileBottomNavigationBar extends StatelessWidget {
  const ProfileBottomNavigationBar({super.key});

  static const _items = [
    _ProfileNavigationItem('Home', 'profile_nav_home.svg'),
    _ProfileNavigationItem('Reports', 'profile_nav_reports.svg'),
    _ProfileNavigationItem('Tickets', 'profile_nav_tickets.svg'),
    _ProfileNavigationItem(
      'Profile',
      'profile_nav_profile.svg',
      selected: true,
    ),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          for (final item in _items)
            Expanded(
              child: _ProfileBottomNavigationTab(
                item: item,
                onTap: item.selected
                    ? null
                    : () {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text('${item.label} is coming soon.'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                      },
              ),
            ),
        ],
      ),
    ),
  );
}

class _ProfileNavigationItem {
  const _ProfileNavigationItem(
    this.label,
    this.iconAsset, {
    this.selected = false,
  });

  final String label;
  final String iconAsset;
  final bool selected;
}

class _ProfileBottomNavigationTab extends StatelessWidget {
  const _ProfileBottomNavigationTab({required this.item, this.onTap});

  final _ProfileNavigationItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = item.selected ? AppColors.orange : const Color(0xFF8A93A6);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 3,
              child: item.selected
                  ? Container(
                      width: 26,
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            SvgPicture.asset(
              'assets/images/figma/${item.iconAsset}',
              width: 24,
              height: 24,
            ),
            const SizedBox(height: 6),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                color: color,
                fontSize: 11,
                height: 1.1,
                fontWeight: item.selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
