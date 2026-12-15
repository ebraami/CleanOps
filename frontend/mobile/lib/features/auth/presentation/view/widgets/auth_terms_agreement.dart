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
                    children: const [
                      TextSpan(text: 'I agree to the '),
                      TextSpan(
                        text: 'Terms of Service',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      TextSpan(text: '\nand '),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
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
