import 'package:clean_ops/core/widgets/clean_ops_input.dart';
import 'package:flutter/material.dart';

class CitizenSignupField extends StatelessWidget {
  const CitizenSignupField({required this.hint, required this.iconAsset, required this.controller, required this.validator, this.errorText, this.keyboardType, this.textInputAction = TextInputAction.next, this.isPassword = false, this.maxLength, this.onChanged, super.key});
  final String hint;
  final String iconAsset;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final bool isPassword;
  final int? maxLength;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => CleanOpsInput(
    hint: hint, iconAsset: iconAsset, controller: controller,
    keyboardType: keyboardType, textInputAction: textInputAction,
    validator: validator, errorText: errorText, isPassword: isPassword,
    maxLength: maxLength, onChanged: onChanged,
  );
}