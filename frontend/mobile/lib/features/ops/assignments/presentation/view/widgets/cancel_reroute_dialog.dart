import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class CancelRerouteDialog extends StatelessWidget {
  const CancelRerouteDialog({super.key});

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 32),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(
                color: AppColors.errorFill,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.alt_route, color: AppColors.error),
            ),
            const SizedBox(height: 14),
            Text('Cancel & Re-route?', style: AppTextStyles.modalTitle),
            const SizedBox(height: 8),
            Text(
              'Cancelling closes this assignment and atomically re-routes the report to the next best active team and service area covering this location.',
              textAlign: TextAlign.center,
              style: AppTextStyles.modalBody,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Cancel & Re-route'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep Assignment'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
