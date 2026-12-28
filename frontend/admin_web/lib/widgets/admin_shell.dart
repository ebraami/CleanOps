import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminShell extends StatelessWidget {
  const AdminShell({
    required this.session,
    required this.currentPath,
    required this.title,
    required this.subtitle,
    required this.child,
    this.actions,
    super.key,
  });

  final AdminSession session;
  final String currentPath;
  final String title;
  final String subtitle;
  final Widget child;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final user = session.user;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final isCompact = width < 960;
        final rail = _NavRail(
          currentPath: currentPath,
          pendingCount: session.pendingApplicationsCount,
          onNavigate: (path) {
            if (isCompact) Navigator.of(context).maybePop();
            context.go(path);
          },
          onLogout: () {
            session.signOut();
            context.go('/admin/login');
          },
        );

        return Scaffold(
          backgroundColor: AdminColors.canvas,
          drawer: isCompact ? Drawer(width: AdminColors.railWidth, child: rail) : null,
          body: Row(
            children: [
              if (!isCompact)
                SizedBox(width: AdminColors.railWidth, child: rail),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      constraints: const BoxConstraints(minHeight: 76),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        color: AdminColors.card,
                        border: Border(
                          bottom: BorderSide(color: AdminColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (isCompact) ...[
                            Builder(
                              builder: (ctx) => IconButton(
                                icon: const Icon(Icons.menu),
                                onPressed: () => Scaffold.of(ctx).openDrawer(),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.navy,
                                  ),
                                ),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AdminColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (actions != null) ...[
                            const SizedBox(width: 8),
                            Wrap(spacing: 8, runSpacing: 6, children: actions!),
                            const SizedBox(width: 12),
                          ],
                          if (user != null)
                            Flexible(
                              flex: 0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 230),
                                child: InkWell(
                                  onTap: () => context.go('/admin/profile'),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    padding:
                                        const EdgeInsets.fromLTRB(6, 5, 14, 5),
                                    decoration: BoxDecoration(
                                      color: AdminColors.canvas,
                                      borderRadius: BorderRadius.circular(999),
                                      border:
                                          Border.all(color: AdminColors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 17,
                                          backgroundColor: AdminColors.navy,
                                          child: Text(
                                            user.initials,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (!isCompact) ...[
                                          const SizedBox(width: 10),
                                          Flexible(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  user.fullName.isEmpty
                                                      ? user.email
                                                      : user.fullName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: AdminColors.navy,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                StatusBadge(
                                                  label: user.role.isEmpty
                                                      ? 'PLATFORM_ADMIN'
                                                      : user.role,
                                                  tone: AdminBadgeTone.info,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1200),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NavRail extends StatelessWidget {
  const _NavRail({
    required this.currentPath,
    required this.pendingCount,
    required this.onNavigate,
    required this.onLogout,
  });

  final String currentPath;
  final int pendingCount;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AdminColors.navy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFF1C3557)),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AdminColors.orange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.eco_outlined,
                    color: AdminColors.navy,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'CleanOps Admin',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Text(
              'CONSOLE',
              style: TextStyle(
                color: AdminColors.railMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
          ),
          _NavItem(
            icon: Icons.dashboard_outlined,
            label: 'Overview',
            selected: currentPath == '/admin/overview',
            onTap: () => onNavigate('/admin/overview'),
          ),
          _NavItem(
            icon: Icons.fact_check_outlined,
            label: 'Applications',
            selected: currentPath == '/admin/applications',
            badgeCount: pendingCount,
            onTap: () => onNavigate('/admin/applications'),
          ),
          _NavItem(
            icon: Icons.business_outlined,
            label: 'Companies',
            selected: currentPath == '/admin/companies',
            onTap: () => onNavigate('/admin/companies'),
          ),
          _NavItem(
            icon: Icons.category_outlined,
            label: 'Waste Categories',
            selected: currentPath == '/admin/categories',
            onTap: () => onNavigate('/admin/categories'),
          ),
          _NavItem(
            icon: Icons.support_agent_outlined,
            label: 'Feedback Tickets',
            selected: currentPath == '/admin/tickets',
            onTap: () => onNavigate('/admin/tickets'),
          ),
          const Spacer(),
          const Divider(color: Color(0xFF1C3557), height: 1),
          const SizedBox(height: 10),
          _NavItem(
            icon: Icons.person_outline,
            label: 'Admin Profile',
            selected: currentPath == '/admin/profile',
            onTap: () => onNavigate('/admin/profile'),
          ),
          _NavItem(
            icon: Icons.logout_outlined,
            label: 'Log Out',
            selected: false,
            onTap: onLogout,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected ? AdminColors.navyHover : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: selected
                ? const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: AdminColors.orange, width: 3),
                    ),
                  )
                : null,
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? AdminColors.orange : AdminColors.railMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected ? Colors.white : AdminColors.railText,
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AdminColors.orange,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeCount.toString(),
                      style: const TextStyle(
                        color: AdminColors.navy,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
