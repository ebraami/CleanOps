import 'package:flutter/material.dart';

class RoleOptionModel {
  const RoleOptionModel({
    required this.title,
    required this.description,
    required this.iconAsset,
    required this.route,
    this.requiresApproval = false,
    this.iconBackground = const Color(0xFFE1EFE5),
    this.iconColor = const Color(0xFF267344),
  });

  final String title;
  final String description;
  final String iconAsset;
  final String route;
  final bool requiresApproval;
  final Color iconBackground;
  final Color iconColor;
}
