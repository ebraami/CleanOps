import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SecondaryButton(
      label: label,
      onPressed: onPressed,
      leading: SvgPicture.asset(
        'assets/images/figma/icon_google.svg',
        width: 22,
        height: 22,
      ),
    );
  }
}
