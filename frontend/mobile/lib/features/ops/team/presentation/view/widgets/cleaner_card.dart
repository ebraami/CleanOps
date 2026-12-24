import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';

class CleanerCard extends StatelessWidget {
  const CleanerCard({required this.cleaner, super.key});
  final SharedCleaner cleaner;

  @override
  Widget build(BuildContext context) {
    final parts = cleaner.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final initials = parts.map((part) => part.characters.first).join();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: CircleAvatar(
                child: Text(initials.isEmpty ? '?' : initials),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cleaner.fullName,
                    style: AppTextStyles.inputText.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (cleaner.phone?.trim().isNotEmpty == true)
                    Text(cleaner.phone!, style: AppTextStyles.caption),
                  const SizedBox(height: 6),
                  StatusBadge(
                    label: cleaner.accountStatus,
                    tone: cleaner.accountStatus == 'ACTIVE'
                        ? StatusBadgeTone.green
                        : StatusBadgeTone.neutral,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
