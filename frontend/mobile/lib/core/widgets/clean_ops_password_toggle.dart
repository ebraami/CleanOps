import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CleanOpsPasswordToggle extends StatelessWidget {
  const CleanOpsPasswordToggle({
    required this.obscureText,
    required this.enabled,
    required this.onToggle,
    super.key,
  });

  final bool obscureText;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final disabledColor = AppColors.textSecondary.withValues(alpha: 0.35);

    return IconButton(
      onPressed: enabled ? onToggle : null,
      icon: obscureText
          ? SvgPicture.asset(
              'assets/images/figma/icon_eye_off.svg',
              width: 20,
              height: 20,
              colorFilter: enabled
                  ? null
                  : ColorFilter.mode(disabledColor, BlendMode.srcIn),
            )
          : Icon(
              Icons.visibility_outlined,
              color: enabled ? AppColors.textSecondary : disabledColor,
              size: 20,
            ),
    );
  }
}
