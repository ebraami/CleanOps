import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/widgets/admin_components.dart';
import 'package:cleanops_admin_web/widgets/admin_shell.dart';
import 'package:flutter/material.dart';

class TicketsScreen extends StatefulWidget {
  const TicketsScreen({
    required this.session,
    this.initialSelectedId,
    super.key,
  });

  final AdminSession session;
  final String? initialSelectedId;

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  static const _tabs = ['OPEN', 'IN_REVIEW', 'RESOLVED', 'CLOSED', 'CANCELLED'];

  bool _loading = true;
  bool _busy = false;
  ApiFailure? _error;
  List<FeedbackTicket> _all = const [];
  String _activeTab = 'OPEN';
  FeedbackTicket? _selected;

  @override
  void initState() {
    super.initState();
    _load(selectId: widget.initialSelectedId);
  }

  @override
  void didUpdateWidget(covariant TicketsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedId != null &&
        widget.initialSelectedId != oldWidget.initialSelectedId) {
      _load(selectId: widget.initialSelectedId);
    }
  }

  Future<void> _load({String? selectId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.session.api.listFeedbackTickets();
      if (!mounted) return;
      FeedbackTicket? target;
      if (selectId != null && selectId.isNotEmpty) {
        target = list.where((t) => t.id == selectId).firstOrNull;
      }
      final nextTab = target?.status ?? _activeTab;
      final tabItems = list.where((t) => t.status == nextTab).toList();
      if (target == null && _selected != null) {
        target = list.where((t) => t.id == _selected!.id).firstOrNull;
      }
      setState(() {
        _all = list;
        _activeTab = nextTab;
        _selected = target ?? tabItems.firstOrNull;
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
          message: 'Could not load feedback tickets. Please retry.',
        );
        _loading = false;
      });
    }
  }

  int _count(String status) => _all.where((t) => t.status == status).length;

  Future<void> _claim(FeedbackTicket ticket) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.session.api.claimTicket(ticket.id);
      if (!mounted) return;
      final prevTab = _activeTab;
      setState(() {
        _activeTab = 'IN_REVIEW';
        _selected = updated;
      });
      await _load();
      if (!mounted) return;
      if (_error != null) {
        setState(() => _activeTab = prevTab);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket claimed → In Review')),
      );
    } on ApiFailure catch (failure) {
      if (failure.statusCode == 409) await _load();
      if (!mounted) return;
      setState(() => _error = failure);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = const ApiFailure(
          code: 'CLAIM_FAILED',
          message: 'Could not claim ticket. Please retry.',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve(FeedbackTicket ticket) async {
    if (_busy) return;
    final updated = await showDialog<FeedbackTicket>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ResolveTicketDialog(
        session: widget.session,
        ticket: ticket,
      ),
    );
    if (updated == null || !mounted) return;
    final prevTab = _activeTab;
    setState(() {
      _activeTab = 'RESOLVED';
      _selected = updated;
    });
    await _load();
    if (!mounted) return;
    if (_error != null) {
      setState(() => _activeTab = prevTab);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ticket resolved → Resolved')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _all.where((t) => t.status == _activeTab).toList();
    return AdminShell(
      session: widget.session,
      currentPath: '/admin/tickets',
      title: 'Feedback Tickets',
      subtitle: 'Review and resolve app feedback submitted by users',
      actions: [
        OutlinedButton.icon(
          onPressed: (_loading || _busy) ? null : _load,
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
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final status in _tabs)
                  ChoiceChip(
                    label: Text('$status (${_count(status)})'),
                    selected: _activeTab == status,
                    selectedColor: AdminColors.navy,
                    labelStyle: TextStyle(
                      color: _activeTab == status
                          ? Colors.white
                          : AdminColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: _busy
                        ? null
                        : (_) {
                            setState(() {
                              _activeTab = status;
                              _selected = _all
                                  .where((t) => t.status == status)
                                  .firstOrNull;
                            });
                          },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 900;
              final listCard = AdminCard(
                padding: const EdgeInsets.all(12),
                child: _loading
                    ? const Column(
                        children: [
                          SkeletonBox(height: 76),
                          SizedBox(height: 10),
                          SkeletonBox(height: 76),
                          SizedBox(height: 10),
                          SkeletonBox(height: 76),
                        ],
                      )
                    : visible.isEmpty
                    ? EmptyPanel(
                        icon: Icons.support_agent_outlined,
                        title: 'No $_activeTab tickets',
                        subtitle: 'No app feedback tickets in this status.',
                      )
                    : Column(
                        children: [
                          for (final ticket in visible)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                color: _selected?.id == ticket.id
                                    ? AdminColors.orangeSoft
                                    : AdminColors.card,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: _selected?.id == ticket.id
                                        ? AdminColors.orange
                                        : AdminColors.border,
                                  ),
                                ),
                                child: ListTile(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  onTap: _busy
                                      ? null
                                      : () => setState(() => _selected = ticket),
                                  title: Text(
                                    ticket.subject,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: AdminColors.navy,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ticket.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_shortRef(ticket.createdBy)} · ${formatRelativeTime(ticket.createdAt)}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AdminColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: StatusBadge(label: ticket.status),
                                ),
                              ),
                            ),
                        ],
                      ),
              );
              final detailCard = AdminCard(
                child: _selected == null
                    ? const EmptyPanel(
                        icon: Icons.chat_bubble_outline,
                        title: 'Select a ticket',
                        subtitle:
                            'Choose a ticket from the list to inspect details.',
                      )
                    : _TicketDetailPanel(
                        ticket: _selected!,
                        busy: _busy,
                        onClaim: () => _claim(_selected!),
                        onResolve: () => _resolve(_selected!),
                      ),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    listCard,
                    const SizedBox(height: 16),
                    detailCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: listCard),
                  const SizedBox(width: 20),
                  Expanded(flex: 3, child: detailCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TicketDetailPanel extends StatelessWidget {
  const _TicketDetailPanel({
    required this.ticket,
    required this.busy,
    required this.onClaim,
    required this.onResolve,
  });

  final FeedbackTicket ticket;
  final bool busy;
  final VoidCallback onClaim;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                ticket.subject,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AdminColors.navy,
                ),
              ),
            ),
            StatusBadge(label: ticket.status),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            StatusBadge(
              label: ticket.ticketType == 'GENERAL_APP_FEEDBACK'
                  ? 'App Feedback'
                  : ticket.ticketType,
              tone: AdminBadgeTone.neutral,
            ),
          ],
        ),
        const Divider(height: 24),
        const Text(
          'Description',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AdminColors.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(ticket.description, style: const TextStyle(fontSize: 14)),
        const Divider(height: 24),
        _MetaRow('Submitted by', _shortRef(ticket.createdBy)),
        _MetaRow('Created at', formatDateTime(ticket.createdAt)),
        if (ticket.reviewedBy != null)
          _MetaRow('Reviewed by', ticket.reviewedBy!),
        if (ticket.resolvedAt != null)
          _MetaRow('Resolved at', formatDateTime(ticket.resolvedAt)),
        if (ticket.resolutionNote != null &&
            ticket.resolutionNote!.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AdminColors.successFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AdminColors.success.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Resolution Note',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: AdminColors.successText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  ticket.resolutionNote!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AdminColors.successText,
                  ),
                ),
              ],
            ),
          ),
        ],
        const Divider(height: 24),
        if (ticket.status == 'OPEN')
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: busy ? null : onClaim,
              icon: const Icon(Icons.assignment_ind_outlined, size: 18),
              label: Text(busy ? 'Claiming…' : 'Claim Ticket'),
            ),
          )
        else if (ticket.status == 'IN_REVIEW')
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: busy ? null : onResolve,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text(busy ? 'Resolving…' : 'Resolve Ticket'),
            ),
          )
        else if (ticket.status == 'RESOLVED')
          const Text(
            'Resolved — waiting for the creator to confirm or reject the resolution.',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: AdminColors.textMuted,
            ),
          )
        else if (ticket.status == 'CLOSED')
          const Text(
            'Confirmed by the creator. This ticket is closed.',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: AdminColors.textMuted,
            ),
          ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AdminColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontSize: 13, color: AdminColors.navy),
            ),
          ),
        ],
      ),
    );
  }
}

String _shortRef(String id) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) return 'Unknown';
  return trimmed.length > 8 ? 'Account #${trimmed.substring(0, 8)}' : trimmed;
}

class _ResolveTicketDialog extends StatefulWidget {
  const _ResolveTicketDialog({
    required this.session,
    required this.ticket,
  });

  final AdminSession session;
  final FeedbackTicket ticket;

  @override
  State<_ResolveTicketDialog> createState() => _ResolveTicketDialogState();
}

class _ResolveTicketDialogState extends State<_ResolveTicketDialog> {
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
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _inlineError = 'Resolution note is required');
      return;
    }
    setState(() {
      _submitting = true;
      _inlineError = null;
      _submitError = null;
    });
    try {
      final updated = await widget.session.api.resolveTicket(
        widget.ticket.id,
        resolutionNote: trimmed,
      );
      if (mounted) Navigator.pop(context, updated);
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
        _submitError = 'Could not resolve ticket. Please retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: const Text('Resolve Feedback Ticket'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.ticket.subject,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              if (_submitError != null) ...[
                ErrorBanner(title: 'Resolve failed', message: _submitError!),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _controller,
                enabled: !_submitting,
                maxLines: 4,
                maxLength: 5000,
                decoration: InputDecoration(
                  labelText: 'Resolution note *',
                  hintText: 'Summarize how this feedback was addressed…',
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
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: Text(_submitting ? 'Resolving…' : 'Resolve Ticket'),
          ),
        ],
      ),
    );
  }
}
