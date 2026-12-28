
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class CompanyTicketsHeader extends StatelessWidget {
  const CompanyTicketsHeader({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tickets',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0B1F3B),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Escalated tickets to resolve',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'My Account',
          child: InkWell(
            onTap: () => context.push('/company/account'),
            borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFECEFF5),
              ),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: Color(0xFF0B1F3B),
              size: 23,
            ),
          ),
        ),
        ),
      ],
    );
  }
}
