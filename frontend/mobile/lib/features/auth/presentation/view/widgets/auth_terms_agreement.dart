import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AuthTermsAgreement extends StatelessWidget {
  const AuthTermsAgreement({
    required this.value,
    required this.onChanged,
    this.fontSize = 13,
    this.errorText,
    super.key,
  });

  final bool value;
  final ValueChanged<bool?> onChanged;
  final double fontSize;
  final String? errorText;

  void _showPolicyDialog(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Close',
              style: TextStyle(color: AppColors.orange),
            ),
          ),
        ],
      ),
    );
  }

  InlineSpan _linkSpan(
    BuildContext context, {
    required String label,
    required String title,
    required String body,
  }) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: GestureDetector(
      onTap: () => _showPolicyDialog(context, title: title, body: body),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.orange,
          fontSize: fontSize,
          height: 1.46,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.orange,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 160),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: value,
                onChanged: onChanged,
                activeColor: AppColors.orange,
                side: WidgetStateBorderSide.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? BorderSide.none
                      : const BorderSide(
                          color: AppColors.authMuted,
                          width: 1.5,
                        ),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text.rich(
                  TextSpan(
                    style: TextStyle(
                      color: AppColors.authMuted,
                      fontSize: fontSize,
                      height: 1.46,
                    ),
                    children: [
                      const TextSpan(text: 'I agree to the '),
                      _linkSpan(
                        context,
                        label: 'Terms of Service',
                        title: 'Terms of Service',
                        body:
                            'By creating a CleanOps Citizen account, you agree to submit accurate street-waste reports and refrain from uploading inappropriate or misleading photos.',
                      ),
                      const TextSpan(text: '\nand '),
                      _linkSpan(
                        context,
                        label: 'Privacy Policy',
                        title: 'Privacy Policy',
                        body:
                            'CleanOps stores your profile details and report media solely to coordinate municipal waste cleanup. You can edit your profile or delete your account at any time from My Profile.',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 30, top: 4),
            child: Text(
              errorText!,
              style: const TextStyle(
                color: Color(0xFFE45151),
                fontSize: 11,
                height: 1.2,
              ),
            ),
          ),
      ],
    ),
  );
}
