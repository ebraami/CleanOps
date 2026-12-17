import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CleanOpsInputPrefixIcon extends StatelessWidget {
  const CleanOpsInputPrefixIcon({
    required this.iconAsset,
    this.enabled = true,
    this.iconColor,
    super.key,
  });

  final String iconAsset;
  final bool enabled;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    ColorFilter? filter;

    if (!enabled) {
      filter = ColorFilter.mode(
        AppColors.textSecondary.withValues(alpha: 0.35),
        BlendMode.srcIn,
      );
    } else if (iconColor != null) {
      filter = ColorFilter.mode(iconColor!, BlendMode.srcIn);
    }

    return Padding(
      padding: const EdgeInsets.only(left: 17, right: 16),
      child: SvgPicture.asset(
        iconAsset,
        width: 20,
        height: 20,
        colorFilter: filter,
      ),
    );
  }
}
