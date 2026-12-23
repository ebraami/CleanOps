import 'package:clean_ops/core/widgets/secondary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SecondaryButton(
      label: label,
      onPressed: isLoading ? null : onPressed,
      leading: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          : SvgPicture.asset(
              'assets/images/figma/icon_google.svg',
              width: 22,
              height: 22,
            ),
    );
  }
}
