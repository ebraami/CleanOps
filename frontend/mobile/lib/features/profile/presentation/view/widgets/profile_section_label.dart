import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class ProfileSectionLabel extends StatelessWidget {
  const ProfileSectionLabel(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title, style: AppTextStyles.sectionLabel.copyWith(height: 1.2));
  }
}
