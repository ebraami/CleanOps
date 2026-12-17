import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ErrorBannerIcon extends StatelessWidget {
  const ErrorBannerIcon({required this.isWarning, super.key});

  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: isWarning ? AppColors.amberIconBg : AppColors.errorIconBg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: isWarning
          ? const Icon(
              Icons.access_time_rounded,
              color: AppColors.amberTitle,
              size: 22,
            )
          : SvgPicture.asset(
              'assets/images/figma/icon_x.svg',
              width: 20,
              height: 20,
            ),
    );
  }
}
