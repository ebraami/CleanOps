import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class HomeSectionLabel extends StatelessWidget {
  const HomeSectionLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) =>
      Text(label, style: AppTextStyles.sectionLabel);
}
