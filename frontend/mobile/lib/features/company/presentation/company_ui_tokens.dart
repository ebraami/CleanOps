import 'package:flutter/material.dart';

import 'package:clean_ops/core/constants/app_colors.dart';

abstract class CompanyUiTokens {
  CompanyUiTokens._();

  // Screen layout
  static const double screenHorizontalPadding = 24;
  static const double screenTopPadding = 16;
  static const double screenBottomPadding = 24;
  static const double sectionSpacing = 24;
  static const double itemSpacing = 12;

  // Cards
  static const double cardRadius = 18;
  static const double cardPadding = 16;
  static const double cardBorderWidth = 1;

  // Inputs
  static const double inputHeight = 54;
  static const double inputRadius = 18;

  // Buttons
  static const double primaryButtonHeight = 58;
  static const double primaryButtonRadius = 29;
  static const double secondaryButtonHeight = 54;
  static const double modalButtonHeight = 50;

  // Bottom navigation
  static const double bottomNavHeight = 80;

  // Dashboard KPI cards
  static const double kpiCardHeight = 104;
  static const double kpiCardRadius = 18;

  // Shared colors
  static const Color navy = AppColors.navy;
  static const Color orange = AppColors.orange;
  static const Color background = AppColors.background;
  static const Color surface = AppColors.surface;
  static const Color border = AppColors.border;
  static const Color secondaryText = AppColors.textSecondary;
  static const Color error = AppColors.error;
  static const Color success = AppColors.success;

  // Status colors
  static const Color pendingBackground = Color(0xFFFFF4E0);
  static const Color pendingForeground = Color(0xFF7A4A00);

  static const Color activeBackground = Color(0xFFE8F5EA);
  static const Color activeForeground = Color(0xFF1E6B2B);

  static const Color inactiveBackground = Color(0xFFF1F3F5);
  static const Color inactiveForeground = Color(0xFF647789);

  static const Color rejectedBackground = Color(0xFFFDECEC);
  static const Color rejectedForeground = Color(0xFF8A1F17);

  // Shadows
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x0A1A264D), blurRadius: 12, offset: Offset(0, 4)),
  ];

  // Common card decoration
  static BoxDecoration cardDecoration({
    Color color = surface,
    double radius = cardRadius,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: cardBorderWidth),
      boxShadow: cardShadow,
    );
  }
}
