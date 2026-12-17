import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Center(
      child: Image.asset(
        'assets/images/brand/logo_horizontal.png',
        width: (width * 0.56).clamp(190, 220).toDouble(),
        height: 78,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Text(
          'CleanOps',
          style: TextStyle(
            fontSize: width * 0.09,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
      ),
    );
  }
}
