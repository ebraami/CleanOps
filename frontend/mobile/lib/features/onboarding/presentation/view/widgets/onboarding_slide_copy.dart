import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class OnboardingSlideCopy extends StatelessWidget {
  const OnboardingSlideCopy({
    required this.slide,
    required this.scale,
    super.key,
  });

  final OnboardingSlide slide;
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        slide.title,
        textAlign: TextAlign.center,
        style: GoogleFonts.plusJakartaSans(
          color: AppColors.navy,
          fontSize: 31 * scale,
          height: 40 / 31,
          fontWeight: FontWeight.w700,
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: 18 * scale),
        child: Text(
          slide.description,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF1F2937),
            fontSize: 15 * scale,
            height: 23 / 15,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    ],
  );
}
