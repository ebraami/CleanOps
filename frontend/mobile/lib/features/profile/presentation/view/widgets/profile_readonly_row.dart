import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileReadonlyRow extends StatelessWidget {
  const ProfileReadonlyRow({
    required this.label,
    required this.value,
    this.showLock = false,
    super.key,
  });

  final String label;
  final String value;
  final bool showLock;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.navy,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (showLock) ...[
                const SizedBox(width: 6),
                SvgPicture.asset(
                  'assets/images/figma/profile_icon_lock.svg',
                  width: 14,
                  height: 14,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
