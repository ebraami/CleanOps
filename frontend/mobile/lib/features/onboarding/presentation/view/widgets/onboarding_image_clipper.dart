import 'package:flutter/material.dart';

class OnboardingImageClipper extends CustomClipper<Path> {
  const OnboardingImageClipper();

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.91)
      ..cubicTo(
        size.width * 0.77,
        size.height * 1.01,
        size.width * 0.40,
        size.height * 0.99,
        0,
        size.height * 0.94,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
