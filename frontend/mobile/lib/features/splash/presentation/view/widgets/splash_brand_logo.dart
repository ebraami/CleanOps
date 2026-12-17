import 'dart:math' as math;

import 'package:clean_ops/core/widgets/custom_brand_mark.dart';
import 'package:clean_ops/core/widgets/custom_brand_wordmark.dart';
import 'package:clean_ops/features/splash/presentation/view/widgets/splash_session_loader.dart';
import 'package:flutter/material.dart';

class CustomSplashLogo extends StatelessWidget {
  const CustomSplashLogo({
    required this.scale,
    required this.safeTopInset,
    super.key,
  });

  final double scale;
  final double safeTopInset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: math.max(0, 150 * scale - safeTopInset),
          left: 0,
          right: 0,
          child: Center(
            child: CustomBrandMark(width: 200 * scale, height: 185 * scale),
          ),
        ),
        Positioned(
          top: math.max(0, 344 * scale - safeTopInset),
          left: 0,
          right: 0,
          child: Center(
            child: CustomBrandWordmark(width: 262 * scale, height: 51 * scale),
          ),
        ),
        Positioned(
          top: math.max(0, 414 * scale - safeTopInset),
          left: 0,
          right: 0,
          child: Center(child: SplashSessionLoader(scale: scale)),
        ),
      ],
    );
  }
}
