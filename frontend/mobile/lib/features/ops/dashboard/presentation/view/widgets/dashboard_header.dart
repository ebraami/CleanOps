import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/ops/dashboard/presentation/cubit/ops_dashboard_state.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class DashboardHeader extends StatelessWidget {
  const DashboardHeader({this.state, super.key});
  final OpsDashboardReady? state;

  @override
  Widget build(BuildContext context) {
    final ready = state;
    final router = GoRouter.maybeOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Dashboard', style: AppTextStyles.screenTitle),
            ),
            if (router != null)
              IconButton(
                tooltip: 'Profile',
                onPressed: () => router.go('/ops/profile'),
                icon: const Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.navy,
                ),
              ),
          ],
        ),
        if (ready != null) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(ready.area.name, style: AppTextStyles.subtitle),
              if (ready.area.zoneCode?.trim().isNotEmpty == true)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2F8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    ready.area.zoneCode!,
                    style: AppTextStyles.caption,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 3),
                child: Icon(
                  Icons.hub_outlined,
                  size: 14,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${ready.team.name} · ${ready.team.activeCleanersCount} active ${ready.team.activeCleanersCount == 1 ? 'cleaner' : 'cleaners'}',
                  style: AppTextStyles.caption,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
