import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  bool _loading = true;
  ApiFailure? _error;
  PlatformStats? _stats;
  List<ApplicationItem> _pendingApps = const [];
  List<FeedbackTicket> _feedbackTickets = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final gen = widget.session.generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.session.api.getPlatformStats(),
        widget.session.api.listApplications(status: 'PENDING'),
        widget.session.api.listFeedbackTickets(),
      ]);
      if (!mounted) return;
      final stats = results[0] as PlatformStats;
      final apps = List<ApplicationItem>.from(
        results[1] as List<ApplicationItem>,
      )..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
      final tickets = List<FeedbackTicket>.from(
        results[2] as List<FeedbackTicket>,
      )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      widget.session.setPendingApplicationsCount(
        apps.length,
        forGeneration: gen,
      );
      setState(() {
        _stats = stats;
        _pendingApps = apps;
        _feedbackTickets = tickets;
        _loading = false;
      });
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = const ApiFailure(
          code: 'LOAD_ERROR',
          message: 'Could not load platform overview metrics.',
        );
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return AdminShell(
      session: widget.session,
      currentPath: '/admin/overview',
      title: 'Platform Overview',
      subtitle: 'Live governance metrics across companies, reports, and feedback',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 17),
          label: const Text('Refresh'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            ErrorBanner(
              title: _error!.code,
              message: _error!.message,
              onRetry: _load,
            ),
            const SizedBox(height: 20),
          ],
          if (_error == null || _stats != null) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 4
                    : constraints.maxWidth >= 520
                    ? 2
                    : 1;
                const spacing = 16.0;
                final itemWidth =
                    (constraints.maxWidth - (columns - 1) * spacing) / columns;
                final cards = _loading
                    ? List.generate(
                        4,
                        (_) => SizedBox(
                          width: itemWidth,
                          child: const AdminCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SkeletonBox(width: 120, height: 14),
                                SizedBox(height: 14),
                                SkeletonBox(width: 64, height: 32),
                                SizedBox(height: 8),
                                SkeletonBox(width: 100, height: 12),
                              ],
                            ),
                          ),
                        ),
                      )
                    : [
                        _KpiCard(
                          width: itemWidth,
                          label: 'Pending Applications',
                          value: '${stats?.pendingApplicationsCount ?? 0}',
                          helper: 'Awaiting admin review',
                          icon: Icons.fact_check_outlined,
                          accent: AdminColors.orange,
                        ),
                        _KpiCard(
                          width: itemWidth,
                          label: 'Active Companies',
                          value: '${stats?.activeCompanies ?? 0}',
                          helper:
                              '${stats?.totalCompanies ?? 0} registered total',
                          icon: Icons.business_outlined,
                          accent: AdminColors.success,
                        ),
                        _KpiCard(
                          width: itemWidth,
                          label: 'Total System Reports',
                          value: '${stats?.totalReports ?? 0}',
                          helper:
                              '${(stats?.resolutionRatePct ?? 0).toStringAsFixed(1)}% resolution rate',
                          icon: Icons.description_outlined,
                          accent: AdminColors.navy,
                        ),
                        _KpiCard(
                          width: itemWidth,
                          label: 'Open Feedback Tickets',
                          value: '${stats?.openFeedbackCount ?? 0}',
                          helper:
                              '${stats?.inReviewFeedbackCount ?? 0} in review · App Feedback',
                          icon: Icons.support_agent_outlined,
                          accent: AdminColors.infoStroke,
                        ),
                      ];
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: cards,
                );
              },
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 900;
                final appsPanel = _QuickTableCard(
                  title: 'Latest Pending Applications',
                  onViewAll: () => context.go('/admin/applications'),
                  child: _loading
                      ? const _TableSkeleton()
                      : _pendingApps.isEmpty
                      ? const EmptyPanel(
                          icon: Icons.inbox_outlined,
                          title: 'No pending applications',
                          subtitle:
                              'All company applications have been reviewed.',
                        )
                      : Column(
                          children: [
                            for (final app in _pendingApps.take(5)) ...[
                              Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  onTap: () => context.go(
                                    '/admin/applications?select=${Uri.encodeQueryComponent(app.id)}',
                                  ),
                                  title: Text(
                                    app.companyName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AdminColors.navy,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${app.applicantName} · ${app.regionName} · ${formatDateShort(app.submittedAt)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => context.go(
                                      '/admin/applications?select=${Uri.encodeQueryComponent(app.id)}',
                                    ),
                                    child: const Text('Review →'),
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                            ],
                          ],
                        ),
                );

                final openTickets = _feedbackTickets
                    .where((t) => t.status == 'OPEN')
                    .toList();
                final ticketsPanel = _QuickTableCard(
                  title: 'Newest App Feedback Tickets',
                  onViewAll: () => context.go('/admin/tickets'),
                  child: _loading
                      ? const _TableSkeleton()
                      : openTickets.isEmpty
                      ? const EmptyPanel(
                          icon: Icons.mark_chat_read_outlined,
                          title: 'No open feedback tickets',
                          subtitle: 'App feedback queue is clear.',
                        )
                      : Column(
                          children: [
                            for (final ticket in openTickets.take(5)) ...[
                              Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  onTap: () => context.go(
                                    '/admin/tickets?select=${Uri.encodeQueryComponent(ticket.id)}',
                                  ),
                                  title: Text(
                                    ticket.subject,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AdminColors.navy,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${formatRelativeTime(ticket.createdAt)} · ${ticket.description}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: StatusBadge(label: ticket.status),
                                ),
                              ),
                              const Divider(height: 1),
                            ],
                          ],
                        ),
                );

                if (stacked) {
                  return Column(
                    children: [
                      appsPanel,
                      const SizedBox(height: 20),
                      ticketsPanel,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: appsPanel),
                    const SizedBox(width: 20),
                    Expanded(child: ticketsPanel),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.label,
    required this.value,
    required this.helper,
    required this.icon,
    required this.accent,
  });

  final double width;
  final String label;
  final String value;
  final String helper;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.textSecondary,
                    ),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: AdminColors.navy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              helper,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AdminColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTableCard extends StatelessWidget {
  const _QuickTableCard({
    required this.title,
    required this.onViewAll,
    required this.child,
  });

  final String title;
  final VoidCallback onViewAll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.navy,
                  ),
                ),
              ),
              TextButton(onPressed: onViewAll, child: const Text('View all')),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _TableSkeleton extends StatelessWidget {
  const _TableSkeleton();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      SkeletonBox(height: 46),
      SizedBox(height: 10),
      SkeletonBox(height: 46),
      SizedBox(height: 10),
      SkeletonBox(height: 46),
    ],
  );
}
