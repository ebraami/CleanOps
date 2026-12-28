import 'dart:convert';

import 'package:clean_ops/core/utils/format_utils.dart';

abstract final class Validators {
  static String? notEmpty(
    String? value, [
    String message = 'This field is required.',
  ]) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  static String? Function(String?) requiredField(String message) =>
      (value) => notEmpty(value, message);

  static String? fullName(String? value) {
    final requiredError = notEmpty(value, 'Please enter your full name.');
    if (requiredError != null) return requiredError;
    final length = value!.trim().length;
    if (length < 2 || length > 150) {
      return 'Full name must be 2–150 characters';
    }
    return null;
  }

  static String? email(String? value) {
    final requiredError = notEmpty(value, 'Please enter your email address.');
    if (requiredError != null) return requiredError;
    final email = value!.trim();
    if (email.length > 255) {
      return 'Email must be 255 characters or less.';
    }
    final isValid = RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$",
    ).hasMatch(email);
    return isValid ? null : 'Enter a valid email address.';
  }

  static String? optionalPhone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (trimmed.length > 30) {
      return 'Phone must be 30 characters or less.';
    }
    final normalized = trimmed.replaceAll(RegExp(r'[\s()-]'), '');
    return RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalized)
        ? null
        : 'Enter a valid phone number.';
  }

  static String? profileOptionalPhone(String? value) => optionalPhone(value);

  static String? phone(String? value) {
    final requiredError = notEmpty(value, 'Please enter your phone number.');
    if (requiredError != null) return requiredError;
    return optionalPhone(value);
  }

  static String? maxLength(String? value, int max, String label) {
    if ((value?.trim().length ?? 0) > max) {
      return '$label must be $max characters or less.';
    }
    return null;
  }

  static String? companyName(String? value) {
    final requiredError = notEmpty(value, 'Please enter your company name.');
    if (requiredError != null) return requiredError;
    final length = value!.trim().length;
    if (length < FieldLimits.companyNameMin ||
        length > FieldLimits.companyNameMax) {
      return 'Company name must be ${FieldLimits.companyNameMin}–${FieldLimits.companyNameMax} characters.';
    }
    return null;
  }

  static String? regionName(String? value) {
    final requiredError = notEmpty(value, 'Please enter your region name.');
    if (requiredError != null) return requiredError;
    final length = value!.trim().length;
    if (length < FieldLimits.regionNameMin ||
        length > FieldLimits.regionNameMax) {
      return 'Region name must be ${FieldLimits.regionNameMin}–${FieldLimits.regionNameMax} characters.';
    }
    return null;
  }

  static String? password(String? value) {
    final requiredError = notEmpty(value, 'Please enter a password.');
    if (requiredError != null) return requiredError;
    final bytes = utf8.encode(value!).length;
    if (value.length < 8 || bytes > FieldLimits.passwordMaxUtf8Bytes) {
      return 'Password must be 8 characters to ${FieldLimits.passwordMaxUtf8Bytes} bytes.';
    }
    return null;
  }

  static String? loginPassword(String? value) {
    final requiredError = notEmpty(value, 'Please enter your password.');
    if (requiredError != null) return requiredError;
    if (utf8.encode(value!).length > FieldLimits.passwordMaxUtf8Bytes) {
      return 'Password must be ${FieldLimits.passwordMaxUtf8Bytes} bytes or less.';
    }
    return null;
  }

  static String? matchesPassword(String? value, String password) {
    final requiredError = notEmpty(value, 'Please confirm your password.');
    if (requiredError != null) return requiredError;
    return value == password ? null : 'Passwords do not match.';
  }
}
