import 'package:clean_ops/core/widgets/clean_ops_input.dart';
import 'package:flutter/material.dart';

class LoginField extends StatelessWidget {
  const LoginField({required this.hint, required this.iconAsset, required this.controller, required this.validator, this.errorText, this.onChanged, this.onFieldSubmitted, this.keyboardType, this.textInputAction = TextInputAction.next, this.isPassword = false, this.enabled = true, this.maxLength, super.key});
  final String hint;
  final String iconAsset;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final bool isPassword;
  final bool enabled;
  final int? maxLength;

  @override
  Widget build(BuildContext context) => CleanOpsInput(
    hint: hint, iconAsset: iconAsset, controller: controller,
    keyboardType: keyboardType, textInputAction: textInputAction,
    validator: validator, errorText: errorText, isPassword: isPassword,
    enabled: enabled, maxLength: maxLength, onChanged: onChanged,
    onFieldSubmitted: onFieldSubmitted,
  );
}