import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AuthSocialButton extends StatelessWidget {
  const AuthSocialButton({
    required this.provider,
    required this.onPressed,
    super.key,
  });

  final String provider;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.white,
          foregroundColor: AppColors.navy,
          side: const BorderSide(color: Color(0xFFECEFF5)),
          shape: const StadiumBorder(),
          elevation: 3,
          shadowColor: AppColors.authShadow,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              'assets/images/figma/icon_google.svg',
              width: 22,
              height: 22,
            ),
            const SizedBox(width: 12),
            Flexible(child: Text('Continue with $provider')),
          ],
        ),
      ),
    );
  }
}
