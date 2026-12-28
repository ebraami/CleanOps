import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ReportWasteButton extends StatelessWidget {
  const ReportWasteButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.orange,
      borderRadius: BorderRadius.circular(29),
      boxShadow: const [
        BoxShadow(
          color: AppColors.orangeGlow,
          blurRadius: 7,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(29),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  'assets/images/figma/citizen_plus.svg',
                  width: 24,
                  height: 24,
                  colorFilter: const ColorFilter.mode(
                    AppColors.navyDeep,
                    BlendMode.srcIn,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Report Street Waste',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.primaryButton.copyWith(
                      color: AppColors.navyDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
