import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// 3-tab Crew shell matching CREW_UI_SPEC.md Screens 25–28 (#144).
class CrewNavigationShell extends StatelessWidget {
  const CrewNavigationShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  static const _tabs = <({String label, IconData icon})>[
    (label: 'My Tasks', icon: Icons.cleaning_services_outlined),
    (label: 'Tickets', icon: Icons.confirmation_number_outlined),
    (label: 'Profile', icon: Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        constraints: const BoxConstraints(minHeight: 74),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < _tabs.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: shell.currentIndex == i,
                  label: _tabs[i].label,
                  child: InkWell(
                    onTap: () => shell.goBranch(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 3,
                          child: shell.currentIndex == i
                              ? Container(
                                  width: 26,
                                  decoration: BoxDecoration(
                                    color: AppColors.orange,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 10),
                        Icon(
                          _tabs[i].icon,
                          size: 23,
                          color: shell.currentIndex == i
                              ? AppColors.orange
                              : const Color(0xFF8A93A6),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _tabs[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            color: shell.currentIndex == i
                                ? AppColors.orange
                                : const Color(0xFF8A93A6),
                            fontSize: 11,
                            height: 1,
                            fontWeight: shell.currentIndex == i
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
