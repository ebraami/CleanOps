import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:flutter/material.dart';

class CitizenPlaceholderView extends StatelessWidget {
  const CitizenPlaceholderView({
    required this.title,
    this.currentTab,
    super.key,
  });

  final String title;
  final String? currentTab;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: Text(title, style: AppTextStyles.screenTitle)),
    body: Center(child: Text('$title — placeholder')),
    bottomNavigationBar: currentTab == null
        ? null
        : CitizenBottomNav(currentPath: currentTab!),
  );
}
