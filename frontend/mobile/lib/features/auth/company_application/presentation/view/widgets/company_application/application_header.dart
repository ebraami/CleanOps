
import 'package:flutter/material.dart';
import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';

class ApplicationHeader extends StatelessWidget {
  const ApplicationHeader({
    required this.onBackPressed,
    super.key,
  });

  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuthBackButton(onPressed: onBackPressed),
        const SizedBox(height: 24),

        const Text(
          'Register your company',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),

        const SizedBox(height: 6),

        const Text(
          'Create your manager account and apply for approval.',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: Color(0xFF4B5563),
          ),
        ),
      ],
    );
  }
}
