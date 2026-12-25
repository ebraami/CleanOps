import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class CrewTaskQueueHeader extends StatelessWidget {
  const CrewTaskQueueHeader({
    required this.firstName,
    required this.teamName,
    super.key,
  });
  final String firstName;
  final String teamName;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hello, $firstName',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.navy,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (router != null)
              IconButton(
                tooltip: 'Profile',
                onPressed: () => router.push('/citizen/profile'),
                icon: const Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.navy,
                ),
              ),
          ],
        ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E8),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          teamName,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.orangeBadgeText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
  }
}

class CrewTaskCounters extends StatelessWidget {
  const CrewTaskCounters({
    required this.assigned,
    required this.inProgress,
    required this.pendingReview,
    super.key,
  });
  final int assigned;
  final int inProgress;
  final int pendingReview;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Assigned', assigned, AppColors.orange),
      ('In Progress', inProgress, const Color(0xFF1867C0)),
      ('Pending Review', pendingReview, const Color(0xFF9A6500)),
    ];
    return Row(
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) const SizedBox(width: 9),
          Expanded(child: _CounterCard(item: items[index])),
        ],
      ],
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({required this.item});
  final (String, int, Color) item;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 96),
    padding: const EdgeInsets.fromLTRB(9, 11, 8, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0C0B1F3B),
          blurRadius: 9,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '${item.$2}',
          style: GoogleFonts.plusJakartaSans(
            color: item.$3,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          item.$1,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            color: AppColors.navy,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
