import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OpsNavigationShell extends StatelessWidget {
  const OpsNavigationShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: (index) => shell.goBranch(index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          label: 'Dashboard',
        ),
        NavigationDestination(
          icon: Icon(Icons.assignment_outlined),
          label: 'Assignments',
        ),
        NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Team'),
      ],
    ),
  );
}
