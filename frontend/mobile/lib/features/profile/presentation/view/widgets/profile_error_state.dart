import 'package:clean_ops/core/widgets/error_banner.dart';
import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:flutter/material.dart';

class ProfileErrorState extends StatelessWidget {
  const ProfileErrorState({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ErrorBanner(title: 'Unable to load profile', message: message),
            const SizedBox(height: 16),
            SecondaryButton(label: 'Try Again', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
