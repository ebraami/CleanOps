import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_bottom_nav.dart';
import 'package:flutter/material.dart';

class ProfileBottomNavigationBar extends StatelessWidget {
  const ProfileBottomNavigationBar({super.key});

  @override
  Widget build(BuildContext context) =>
      const CitizenBottomNav(currentPath: '/citizen/profile');
}
