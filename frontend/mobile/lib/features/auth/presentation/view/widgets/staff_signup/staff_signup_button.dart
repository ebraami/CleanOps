import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';

class StaffSignupButton extends StatelessWidget {
  const StaffSignupButton({
    required this.onPressed,
    this.isLoading = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return PrimaryButton(
      label: 'Create account',
      onPressed: onPressed,
      isLoading: isLoading,
      loadingLabel: 'Creating account...',
    );
  }
}
