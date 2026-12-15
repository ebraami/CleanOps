import 'package:flutter/material.dart';

class CustomSplashBackground extends StatelessWidget {
  const CustomSplashBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/splash_background.png',
      fit: BoxFit.cover,
      alignment: Alignment.center,
    );
  }
}
