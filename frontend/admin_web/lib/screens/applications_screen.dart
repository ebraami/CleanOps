import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({
    required this.session,
    this.initialSelectedId,
    super.key,
  });

  final AdminSession session;
  final String? initialSelectedId;

  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  static const _filters = [
    'PENDING',
    'APPROVED',
    'REJECTED',
    'WITHDRAWN',
    'ALL',
  ];

  final _searchController = TextEditingController();
  bool _loading = true;
  bool _actionBusy = false;
  final _busyNotifier = ValueNotifier<bool>(false);
  ApiFailure? _error;
  List<ApplicationItem> _all = const [];
  String _selectedStatus = 'PENDING';
  String _search = '';
  ApplicationItem? _selected;
  bool _drawerOpen = false;

  @override
  void initState() {
    super.initState();
    _load(selectId: widget.initialSelectedId);
  }

  @override
  void didUpdateWidget(covariant ApplicationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedId != null &&
        widget.initialSelectedId != oldWidget.initialSelectedId) {
      final match = _all
          .where((a) => a.id == widget.initialSelectedId)
          .firstOrNull;
      if (match != null) {
        _openDrawer(match);
      } else {
        _load(selectId: widget.initialSelectedId);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _busyNotifier.dispose();
    super.dispose();
  }

  void _setActionBusy(bool value) {
    _actionBusy = value;
    _busyNotifier.value = value;
  }

  Future<void> _load({String? selectId}) async {
    final gen = widget.session.generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.session.api.listApplications();
      if (!mounted) return;
      final pendingCount = list.where((a) => a.isPending).length;
      widget.session.setPendingApplicationsCount(
        pendingCount,
        forGeneration: gen,
      );
      ApplicationItem? target;
      if (selectId != null && selectId.isNotEmpty) {
        target = list.where((a) => a.id == selectId).firstOrNull;
      } else if (_selected != null) {
        target = list.where((a) => a.id == _selected!.id).firstOrNull;
      }
      setState(() {
        _all = list;
        _selected = target;
        if (selectId != null && target != null) {
          _selectedStatus = target.status;
        }
        _loading = false;
      });
      if (selectId != null && target != null && !_drawerOpen && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_drawerOpen) _openDrawer(target!);
        });
      }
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
          message: 'Could not load company applications. Please retry.',
        );
        _loading = false;
      });
    }
  }

  int _countFor(String status) {
    if (status == 'ALL') return _all.length;
    return _all.where((a) => a.status == status).length;
  }

  List<ApplicationItem> get _filtered {
    final q = _search.trim().toLowerCase();
    return _all.where((item) {
      final matchesStatus =
          _selectedStatus == 'ALL' || item.status == _selectedStatus;
      final matchesQuery =
          q.isEmpty ||
          item.companyName.toLowerCase().contains(q) ||
          item.applicantName.toLowerCase().contains(q) ||
          item.applicantEmail.toLowerCase().contains(q) ||
          item.regionName.toLowerCase().contains(q);
      return matchesStatus && matchesQuery;
    }).toList();
  }

  Future<void> _openDrawer(ApplicationItem app) async {
    if (_actionBusy) return;
    setState(() {
      _selected = app;
      _drawerOpen = true;
    });
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close application detail',
      barrierColor: Colors.black38,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogCtx, _, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: _busyNotifier,
          builder: (_, isBusy, _) => PopScope(
            canPop: !isBusy,
            child: Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: AdminColors.card,
                elevation: 8,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: SizedBox(
                    height: double.infinity,
                    child: SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: _ApplicationDetailPanel(
                          app: app,
                          busy: isBusy,
                          onClose: isBusy
                              ? () {}
                              : () => Navigator.of(dialogCtx).pop(),
                          onApprove: () async {
                            final ok = await _approve(app);
                            if (ok && dialogCtx.mounted) {
                              Navigator.of(dialogCtx).pop();
                            }
                          },
                          onReject: () async {
                            final ok = await _reject(app);
                            if (ok && dialogCtx.mounted) {
                              Navigator.of(dialogCtx).pop();
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (mounted) {
      setState(() => _drawerOpen = false);
    }
  }

  Future<bool> _approve(ApplicationItem app) async {
    if (_actionBusy) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve company application?'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Approving "${app.companyName}" will:',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text('• Provision the company with active = TRUE.'),
              const Text('• Start the company in Setup Mode (0 active teams).'),
              const Text('• Generate a unique inviteCode for staff onboarding.'),
              Text(
                '• Promote ${app.applicantName} to ACTIVE Company Manager.',
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Approve & Provision'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;

    setState(() {
      _setActionBusy(true);
      _error = null;
    });
    try {
      final result = await widget.session.api.approveApplication(app.id);
      widget.session.rememberInviteCode(result.companyId, result.inviteCode);
      await _load();
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Row(
            children: [
              Expanded(
                child: Text(
                  'Approved ${result.companyName}. Invite code: ${result.inviteCode}',
                ),
              ),
              TextButton(
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: result.inviteCode)),
                child: const Text(
                  'Copy',
                  style: TextStyle(color: AdminColors.orange),
                ),
              ),
            ],
          ),
        ),
      );
      return true;
    } on ApiFailure catch (failure) {
      if (failure.statusCode == 409) await _load();
      if (!mounted) return false;
      setState(() => _error = failure);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${failure.code}: ${failure.message}')),
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      const failure = ApiFailure(
        code: 'APPROVE_FAILED',
        message: 'Could not approve application. Please retry.',
      );
      setState(() => _error = failure);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
      return false;
    } finally {
      if (mounted) {
        setState(() => _setActionBusy(false));
      } else {
        _busyNotifier.value = false;
      }
    }
  }

  Future<bool> _reject(ApplicationItem app) async {
    if (_actionBusy) return false;
    final rejected = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RejectApplicationDialog(
        session: widget.session,
        app: app,
      ),
    );
    if (rejected != true || !mounted) return false;
    await _load();
    if (!mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Rejected ${app.companyName}.')),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    return AdminShell(
      session: widget.session,
      currentPath: '/admin/applications',
      title: 'Company Applications',
      subtitle: 'Review, approve, and provision waste management companies',
      actions: [
        OutlinedButton.icon(
          onPressed: (_loading || _actionBusy) ? null : _load,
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
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in _filters)
                      ChoiceChip(
                        label: Text(
                          '${status == 'ALL' ? 'All' : status} (${_countFor(status)})',
                        ),
                        selected: _selectedStatus == status,
                        selectedColor: AdminColors.navy,
                        labelStyle: TextStyle(
                          color: _selectedStatus == status
                              ? Colors.white
                              : AdminColors.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedStatus = status),
                      ),
                  ],
                ),
                SizedBox(
                  width: 280,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search applicant or company…',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _search.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                            )
                          : null,
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() => _search = value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AdminCard(
            padding: EdgeInsets.zero,
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        SkeletonBox(height: 48),
                        SizedBox(height: 10),
                        SkeletonBox(height: 48),
                        SizedBox(height: 10),
                        SkeletonBox(height: 48),
                      ],
                    ),
                  )
                : rows.isEmpty
                ? const EmptyPanel(
                    icon: Icons.folder_open_outlined,
                    title: 'No applications found',
                    subtitle:
                        'Try switching filter tabs or clearing your search query.',
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 880),
                      child: SizedBox(
                        width: 1080,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                              decoration: const BoxDecoration(
                                color: AdminColors.canvas,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(14),
                                ),
                                border: Border(
                                  bottom: BorderSide(color: AdminColors.border),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'Applicant',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'Company & Region',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Capacity',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Submitted',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'Status',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 96,
                                    child: Text(
                                      'Action',
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AdminColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (final app in rows)
                              InkWell(
                                onTap: _actionBusy ? null : () => _openDrawer(app),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selected?.id == app.id
                                        ? AdminColors.orangeSoft
                                        : AdminColors.card,
                                    border: const Border(
                                      bottom: BorderSide(
                                        color: AdminColors.divider,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 16,
                                              backgroundColor: AdminColors.navy,
                                              child: Text(
                                                _initials(app.applicantName),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    app.applicantName,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  Text(
                                                    app.applicantEmail,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          AdminColors.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              app.companyName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              app.regionName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AdminColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          '${app.maxOpsManagers} ops · ${app.maxTeamMembers} team',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          formatDateShort(app.submittedAt),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: StatusBadge(label: app.status),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 96,
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton(
                                            onPressed: _actionBusy
                                                ? null
                                                : () => _openDrawer(app),
                                            child: const Text('Review →'),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ApplicationDetailPanel extends StatelessWidget {
  const _ApplicationDetailPanel({
    required this.app,
    required this.busy,
    required this.onClose,
    required this.onApprove,
    required this.onReject,
  });

  final ApplicationItem app;
  final bool busy;
  final VoidCallback onClose;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Application Detail',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.navy,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close detail',
                icon: const Icon(Icons.close, size: 19),
                onPressed: onClose,
              ),
            ],
          ),
          const Divider(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  app.companyName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.navy,
                  ),
                ),
              ),
              StatusBadge(label: app.status),
            ],
          ),
          const SizedBox(height: 12),
          if (app.status == 'REJECTED' &&
              app.rejectionReason != null &&
              app.rejectionReason!.trim().isNotEmpty) ...[
            WarningCallout(
              title: 'Rejection Reason',
              message: app.rejectionReason!,
            ),
            const SizedBox(height: 14),
          ],
          _DetailRow('Applicant', '${app.applicantName}\n${app.applicantEmail}'),
          _DetailRow('Region', app.regionName),
          _DetailRow('Headquarters', app.headquartersAddress),
          _DetailRow('Registration No', app.registrationNo),
          _DetailRow('Contact Email', app.contactEmail),
          _DetailRow('Contact Phone', app.contactPhone),
          _DetailRow(
            'Capacity Limits',
            '${app.maxOpsManagers} Ops Managers · ${app.maxTeamMembers} Team Members',
          ),
          _DetailRow('Description', app.description),
          _DetailRow('Submitted At', formatDateTime(app.submittedAt)),
          if (app.reviewedAt != null)
            _DetailRow('Reviewed At', formatDateTime(app.reviewedAt)),
          if (app.isPending) ...[
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminColors.error,
                      side: const BorderSide(color: AdminColors.error),
                    ),
                    onPressed: busy ? null : onReject,
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : onApprove,
                    child: busy
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AdminColors.navy,
                            ),
                          )
                        : const Text('Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AdminColors.textMuted,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value.trim().isEmpty ? '—' : value,
            style: const TextStyle(
              fontSize: 13,
              color: AdminColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

class _RejectApplicationDialog extends StatefulWidget {
  const _RejectApplicationDialog({
    required this.session,
    required this.app,
  });

  final AdminSession session;
  final ApplicationItem app;

  @override
  State<_RejectApplicationDialog> createState() =>
      _RejectApplicationDialogState();
}

class _RejectApplicationDialogState extends State<_RejectApplicationDialog> {
  final _controller = TextEditingController();
  String? _inlineError;
  String? _submitError;
  bool _submitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _inlineError = 'Rejection reason is required');
      return;
    }
    setState(() {
      _submitting = true;
      _inlineError = null;
      _submitError = null;
    });
    try {
      await widget.session.api.rejectApplication(
        widget.app.id,
        rejectionReason: text,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = '${failure.code}: ${failure.message}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = 'Could not reject application. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: const Text('Reject company application'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Provide a rejection reason for "${widget.app.companyName}". The applicant will see this status.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AdminColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              if (_submitError != null) ...[
                ErrorBanner(title: 'Reject failed', message: _submitError!),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _controller,
                enabled: !_submitting,
                maxLines: 4,
                maxLength: 2000,
                decoration: InputDecoration(
                  labelText: 'Rejection reason *',
                  hintText: 'Explain why the application was rejected…',
                  errorText: _inlineError,
                ),
                onChanged: (_) {
                  if (_inlineError != null) {
                    setState(() => _inlineError = null);
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: _submitting ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AdminColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Rejecting…' : 'Reject Application'),
          ),
        ],
      ),
    );
  }
}
