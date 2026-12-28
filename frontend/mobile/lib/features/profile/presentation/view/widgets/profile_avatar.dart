import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({required this.fullName, super.key});

  final String fullName;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SvgPicture.asset('assets/images/figma/profile_avatar.svg'),
          Text(
            initialsFromName(fullName),
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.white,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
