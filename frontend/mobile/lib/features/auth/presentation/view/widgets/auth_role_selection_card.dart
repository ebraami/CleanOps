import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/role_approval_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AuthRoleSelectionCard extends StatelessWidget {
  const AuthRoleSelectionCard({
    required this.title,
    required this.description,
    required this.iconAsset,
    required this.onTap,
    this.selected = false,
    this.badgeLabel,
    this.badgeIconAsset = 'assets/images/figma/icon_approval.svg',
    this.requiresApproval = false,
    this.iconBackground = const Color(0xFFE1EFE5),
    this.iconColor = const Color(0xFF267344),
    super.key,
  });

  final String title;
  final String description;
  final String iconAsset;
  final VoidCallback onTap;
  final bool selected;
  final String? badgeLabel;
  final String badgeIconAsset;
  final bool requiresApproval;
  final Color iconBackground;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 340;
      final iconSize = compact ? 52.0 : 60.0;
      final textScale = context.widthScale;
      return Material(
        color: AppColors.white,
        elevation: 2,
        shadowColor: AppColors.authShadow,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 112 : 126),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFFFF8F1) : AppColors.white,
              border: Border.all(
                color: selected ? AppColors.orange : AppColors.border,
                width: selected ? 1.8 : 1.2,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    shape: BoxShape.circle,
                  ),
                  padding: EdgeInsets.all(compact ? 13 : 17),
                  child: SvgPicture.asset(
                    iconAsset,
                    colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                  ),
                ),
                SizedBox(width: compact ? 10 : 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 15 * textScale,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: TextStyle(
                          color: AppColors.authMuted,
                          fontSize: 11 * textScale,
                          height: 1.25,
                        ),
                      ),
                      if (badgeLabel != null || requiresApproval) ...[
                        const SizedBox(height: 4),
                        RoleApprovalChip(
                          label: badgeLabel ?? 'Requires Approval',
                          iconAsset: badgeIconAsset,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SvgPicture.asset(
                  'assets/images/figma/icon_chevron_right.svg',
                  width: 14,
                  height: 14,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
