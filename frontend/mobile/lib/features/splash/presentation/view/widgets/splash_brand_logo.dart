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
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(vertical: 16 * scale, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomBrandMark(width: 200 * scale, height: 185 * scale),
            SizedBox(height: 12 * scale),
            CustomBrandWordmark(width: 262 * scale, height: 51 * scale),
            SizedBox(height: 20 * scale),
            SplashSessionLoader(scale: scale),
          ],
        ),
      ),
    );
  }
}
