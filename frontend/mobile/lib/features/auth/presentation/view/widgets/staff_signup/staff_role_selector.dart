import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class StaffRoleSelector extends StatelessWidget {
  const StaffRoleSelector({
    required this.selectedRole,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final String selectedRole;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SELECT YOUR ROLE',
          style: TextStyle(
            color: enabled
                ? AppColors.navy
                : AppColors.textSecondary.withValues(alpha: 0.45),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _RoleCard(
                title: 'Operations Manager',
                subtitle: 'Manage operations',
                icon: Icons.manage_accounts_outlined,
                selected: selectedRole == 'OPERATIONS_MANAGER',
                enabled: enabled,
                onTap: () => onChanged('OPERATIONS_MANAGER'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _RoleCard(
                title: 'Team Member',
                subtitle: 'Field team staff',
                icon: Icons.groups_outlined,
                selected: selectedRole == 'TEAM_MEMBER',
                enabled: enabled,
                onTap: () => onChanged('TEAM_MEMBER'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.enabled,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color disabledColor = AppColors.textSecondary.withValues(alpha: 0.35);

    return AbsorbPointer(
      absorbing: !enabled,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
            decoration: BoxDecoration(
              color: !enabled
                  ? const Color(0xFFF3F4F6)
                  : selected
                  ? const Color(0xFFFFF4E8)
                  : AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: !enabled
                    ? AppColors.border.withValues(alpha: 0.55)
                    : selected
                    ? AppColors.orange
                    : AppColors.border,
                width: selected && enabled ? 1.7 : 1,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 27,
                  color: !enabled
                      ? disabledColor
                      : selected
                      ? AppColors.orange
                      : AppColors.navy,
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: enabled ? AppColors.navy : disabledColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: enabled ? AppColors.textSecondary : disabledColor,
                    fontSize: 10,
                  ),
                ),
                if (selected && enabled) ...[
                  const SizedBox(height: 8),
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.orange,
                    size: 17,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
