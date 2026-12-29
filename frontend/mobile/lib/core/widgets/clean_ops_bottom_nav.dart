import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

class CleanOpsBottomNavItem {
  const CleanOpsBottomNavItem({
    required this.label,
    this.iconAsset,
    this.activeIconAsset,
    this.iconData,
    this.tintSvg = true,
  });

  final String label;
  final String? iconAsset;
  final String? activeIconAsset;
  final IconData? iconData;
  final bool tintSvg;
}

/// Shared bottom navigation bar enforcing WCAG AA contrast (#526071 inactive,
/// #A24B05 active text/icon with brand orange indicator), ellipsis overflow,
/// minHeight 76, and proper semantics across all roles.
class CleanOpsBottomNav extends StatelessWidget {
  const CleanOpsBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final List<CleanOpsBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    assert(currentIndex >= 0 && currentIndex < items.length);
    return SafeArea(
      top: false,
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: _NavButton(
                  item: items[i],
                  selected: i == currentIndex,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final CleanOpsBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.orangeText : AppColors.navInactive;
    final asset = selected
        ? (item.activeIconAsset ?? item.iconAsset)
        : item.iconAsset;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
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
                const SizedBox(height: 10),
                if (asset != null)
                  SvgPicture.asset(
                    asset,
                    width: 24,
                    height: 24,
                    colorFilter: item.tintSvg
                        ? ColorFilter.mode(color, BlendMode.srcIn)
                        : null,
                  )
                else
                  Icon(item.iconData ?? Icons.circle, size: 24, color: color),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: color,
                      fontSize: 11,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
