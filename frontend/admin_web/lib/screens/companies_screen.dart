import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({required this.session, super.key});

  final AdminSession session;

  @override
  State<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends State<CompaniesScreen> {
  bool _loading = true;
  ApiFailure? _error;
  List<CompanyItem> _companies = const [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.session.api.listCompanies();
      if (!mounted) return;
      setState(() {
        _companies = list;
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
          message: 'Could not load registered companies. Please retry.',
        );
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final rows = _companies.where((c) {
      final code =
          (c.inviteCode != null && c.inviteCode!.isNotEmpty
                  ? c.inviteCode!
                  : (widget.session.inviteCodeForCompany(c.id) ?? ''))
              .toLowerCase();
      return q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.regionName.toLowerCase().contains(q) ||
          c.registrationNo.toLowerCase().contains(q) ||
          code.contains(q);
    }).toList();

    return AdminShell(
      session: widget.session,
      currentPath: '/admin/companies',
      title: 'Registered Companies',
      subtitle: 'Approved waste companies, staff capacity, and setup readiness',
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
            const SizedBox(height: 16),
          ],
          AdminCard(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${rows.length} ${rows.length == 1 ? 'company' : 'companies'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AdminColors.textSecondary,
                  ),
                ),
                SizedBox(
                  width: 280,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search name, region, or invite code…',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() => _search = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminCard(
            padding: EdgeInsets.zero,
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        SkeletonBox(height: 52),
                        SizedBox(height: 10),
                        SkeletonBox(height: 52),
                        SizedBox(height: 10),
                        SkeletonBox(height: 52),
                      ],
                    ),
                  )
                : rows.isEmpty
                ? EmptyPanel(
                    icon: Icons.business_outlined,
                    title: _companies.isEmpty
                        ? 'No companies yet'
                        : 'No matching companies',
                    subtitle: _companies.isEmpty
                        ? 'Approve a pending company application to provision it here.'
                        : 'Try clearing or adjusting your search query.',
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: DataTable(
                      columnSpacing: 20,
                      horizontalMargin: 16,
                      headingRowColor: WidgetStateProperty.all(
                        AdminColors.canvas,
                      ),
                      dataRowMinHeight: 62,
                      dataRowMaxHeight: 74,
                      columns: const [
                        DataColumn(label: Text('Company')),
                        DataColumn(label: Text('Region')),
                        DataColumn(label: Text('Invite Code')),
                        DataColumn(label: Text('Ops Managers')),
                        DataColumn(label: Text('Team Members')),
                        DataColumn(label: Text('Active Teams')),
                        DataColumn(label: Text('Status')),
                      ],
                      rows: [
                        for (final company in rows)
                          DataRow(
                            cells: [
                              DataCell(
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      company.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      company.registrationNo,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AdminColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(Text(company.regionName)),
                              DataCell(_inviteCodeCell(company)),
                              DataCell(
                                _CapacityBar(
                                  occupied: company.occupiedOpsManagers,
                                  max: company.maxOpsManagers,
                                ),
                              ),
                              DataCell(
                                _CapacityBar(
                                  occupied: company.occupiedTeamMembers,
                                  max: company.maxTeamMembers,
                                ),
                              ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${company.activeTeamsCount}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (company.isSetupMode) ...[
                                      const SizedBox(width: 8),
                                      const StatusBadge(
                                        label: 'Setup Mode',
                                        tone: AdminBadgeTone.warning,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              DataCell(
                                StatusBadge(
                                  label: company.active ? 'ACTIVE' : 'INACTIVE',
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Note: occupied = ACTIVE + PENDING_APPROVAL staff.',
            style: TextStyle(fontSize: 12, color: AdminColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _inviteCodeCell(CompanyItem company) {
    final raw = company.inviteCode;
    final code = (raw != null && raw.isNotEmpty)
        ? raw
        : widget.session.inviteCodeForCompany(company.id);
    if (code == null || code.isEmpty) {
      return const Text(
        'Issued on approval',
        style: TextStyle(fontSize: 12, color: AdminColors.textMuted),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectableText(
          code,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
            color: AdminColors.navy,
          ),
        ),
        IconButton(
          tooltip: 'Copy invite code',
          icon: const Icon(Icons.copy, size: 16),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Copied invite code $code')),
            );
          },
        ),
      ],
    );
  }
}

class _CapacityBar extends StatelessWidget {
  const _CapacityBar({required this.occupied, required this.max});

  final int occupied;
  final int max;

  @override
  Widget build(BuildContext context) {
    final ratio = max <= 0 ? 0.0 : (occupied / max).clamp(0.0, 1.0);
    return SizedBox(
      width: 112,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$occupied / $max',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AdminColors.border,
              color: ratio >= 0.9 ? AdminColors.error : AdminColors.orange,
            ),
          ),
        ],
      ),
    );
  }
}
