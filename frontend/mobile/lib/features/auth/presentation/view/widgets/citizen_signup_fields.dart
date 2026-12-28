import 'package:clean_ops/core/utils/responsive_spacing.dart';
import 'package:clean_ops/core/utils/validators.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_field.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/password_strength_meter.dart';
import 'package:flutter/material.dart';

class CitizenSignupFields extends StatelessWidget {
  const CitizenSignupFields({
    required this.nameController,
    required this.emailController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmController,
    required this.onPasswordChanged,
    this.confirmFieldKey,
    this.enabled = true,
    this.onFieldChanged,
    this.fieldErrors = const {},
    super.key,
  });
  final TextEditingController nameController,
      emailController,
      phoneController,
      passwordController,
      confirmController;
  final VoidCallback onPasswordChanged;
  final GlobalKey<FormFieldState<String>>? confirmFieldKey;
  final bool enabled;
  final ValueChanged<String>? onFieldChanged;
  final Map<String, String> fieldErrors;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CitizenSignupField(
        hint: 'Full Name',
        iconAsset: 'assets/images/figma/icon_person.svg',
        controller: nameController,
        enabled: enabled,
        validator: Validators.fullName,
        errorText: fieldErrors['fullName'],
        maxLength: 150,
        onChanged: (_) => onFieldChanged?.call('fullName'),
      ),
      SizedBox(height: context.gap(10)),
      CitizenSignupField(
        hint: 'Email',
        iconAsset: 'assets/images/figma/icon_mail.svg',
        controller: emailController,
        enabled: enabled,
        keyboardType: TextInputType.emailAddress,
        validator: Validators.email,
        errorText: fieldErrors['email'],
        maxLength: 255,
        onChanged: (_) => onFieldChanged?.call('email'),
      ),
      SizedBox(height: context.gap(10)),
      CitizenSignupField(
        hint: 'Phone (optional)',
        iconAsset: 'assets/images/figma/icon_phone.svg',
        controller: phoneController,
        enabled: enabled,
        keyboardType: TextInputType.phone,
        validator: Validators.optionalPhone,
        errorText: fieldErrors['phone'],
        maxLength: 30,
        onChanged: (_) => onFieldChanged?.call('phone'),
      ),
      SizedBox(height: context.gap(10)),
      CitizenSignupField(
        hint: 'Password',
        iconAsset: 'assets/images/figma/icon_lock.svg',
        controller: passwordController,
        enabled: enabled,
        keyboardType: TextInputType.visiblePassword,
        validator: Validators.password,
        errorText: fieldErrors['password'],
        maxLength: 128,
        isPassword: true,
        onChanged: (_) => onPasswordChanged(),
      ),
      SizedBox(height: context.gap(8)),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: passwordController,
        builder: (context, value, _) =>
            PasswordStrengthMeter(password: value.text),
      ),
      SizedBox(height: context.gap(8)),
      CitizenSignupField(
        hint: 'Confirm Password',
        iconAsset: 'assets/images/figma/icon_lock.svg',
        controller: confirmController,
        fieldKey: confirmFieldKey,
        enabled: enabled,
        keyboardType: TextInputType.visiblePassword,
        textInputAction: TextInputAction.done,
        validator: (value) =>
            Validators.matchesPassword(value, passwordController.text),
        errorText: fieldErrors['confirmPassword'],
        maxLength: 128,
        isPassword: true,
        onChanged: (_) => onFieldChanged?.call('confirmPassword'),
      ),
    ],
  );
}
