import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CrewSectionCard extends StatelessWidget {
  const CrewSectionCard({required this.title, required this.child, super.key});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.navy,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 11),
        child,
      ],
    ),
  );
}

class CrewInfoTag extends StatelessWidget {
  const CrewInfoTag({required this.label, super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFF2F5FA),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: crewMutedStyle.copyWith(
        color: AppColors.navy,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class CrewTimelineRow extends StatelessWidget {
  const CrewTimelineRow({required this.label, this.at, this.text, super.key});
  final String label;
  final DateTime? at;
  final String? text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(label, style: crewMutedStyle)),
        Text(
          text ?? (at == null ? '' : crewFormatTime(at!)),
          style: crewBodyStyle,
        ),
      ],
    ),
  );
}

String crewFormatTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} · $hour:$minute';
}

final crewBodyStyle = GoogleFonts.plusJakartaSans(
  color: AppColors.bodyText,
  fontSize: 12.5,
  height: 1.4,
);
final crewMutedStyle = GoogleFonts.plusJakartaSans(
  color: AppColors.muted,
  fontSize: 11.5,
);
