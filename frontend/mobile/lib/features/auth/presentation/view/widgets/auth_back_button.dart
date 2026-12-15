import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    alignment: Alignment.centerLeft,
    icon: SvgPicture.asset(
      'assets/images/figma/icon_back_arrow.svg',
      width: 22,
      height: 22,
      colorFilter: const ColorFilter.mode(AppColors.navy, BlendMode.srcIn),
    ),
  );
}
