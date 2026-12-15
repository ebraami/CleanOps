import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AuthSocialSignInDivider extends StatelessWidget {
  const AuthSocialSignInDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFE0E5EC))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            'Or continue with',
            style: TextStyle(
              color: AppColors.authMuted,
              fontSize: (width * .0333).clamp(12, 13).toDouble(),
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFE0E5EC))),
      ],
    );
  }
}
