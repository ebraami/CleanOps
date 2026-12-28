import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Operations Manager Area Tickets queue (OPS_UI_SPEC Screen 23).
class OpsAreaTicketsTab extends StatefulWidget {
  const OpsAreaTicketsTab({this.apiConsumer, super.key});

  final ApiConsumer? apiConsumer;

  @override
  State<OpsAreaTicketsTab> createState() => _OpsAreaTicketsTabState();
}

class _OpsAreaTicketsTabState extends State<OpsAreaTicketsTab> {
  List<Map<String, dynamic>> _tickets = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  ApiConsumer? get _api =>
      widget.apiConsumer ??
      (getIt.isRegistered<ApiConsumer>() ? getIt<ApiConsumer>() : null);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = _api;
    if (api == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _tickets = const [];
          _error = null;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _loading = _tickets.isEmpty;
        _error = null;
      });
    }
    try {
      final response = await api.get(ApiEndpoint.tickets);
      final raw = response.data is List ? response.data as List : const [];
      final items = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((t) => (t['ticketType']?.toString().toUpperCase() ?? '') == 'REPORT_ISSUE')
          .toList();
      if (mounted) {
        setState(() {
          _tickets = items;
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _friendlyError(error, 'Could not load area tickets.');
        });
      }
    }
  }

  String _friendlyError(Object error, String fallback) {
    if (error is DioException) {
      final parsed = ProblemDetailParser.parse(error);
      if (parsed?.detail?.trim().isNotEmpty == true) return parsed!.detail!.trim();
    }
    return fallback;
  }

  Future<void> _runAction(
    String id,
    Future<void> Function(ApiConsumer api) call,
    String successMessage,
  ) async {
    final api = _api;
    if (api == null || _busyId != null) return;
    setState(() => _busyId = id);
    try {
      await call(api);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(_friendlyError(error, 'Ticket action failed.')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _resolve(String id) async {
    final controller = TextEditingController();
    final note = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            24 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Resolve Ticket', style: AppTextStyles.modalTitle),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 4,
                maxLength: 5000,
                decoration: const InputDecoration(
                  labelText: 'Resolution note (required)',
                  hintText: 'Explain how the issue was resolved',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  Navigator.pop(sheetContext, text);
                },
                child: const Text('Resolve Ticket'),
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    if (note == null || note.isEmpty) return;
    await _runAction(
      id,
      (api) => api.post(
        '${ApiEndpoint.tickets}/$id/resolve',
        data: {'resolutionNote': note},
      ),
      'Ticket resolved.',
    );
  }

  Future<void> _escalate(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Escalate to Company Manager?'),
        content: const Text(
          'This ticket will move to your Company Manager queue for resolution.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Escalate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runAction(
      id,
      (api) => api.post('${ApiEndpoint.tickets}/$id/escalate'),
      'Ticket escalated to Company Manager.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              height: 120,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE9EDF3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
        ],
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.orange,
      onRefresh: _load,
      child: _tickets.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: const [
                SizedBox(height: 60),
                Icon(Icons.confirmation_number_outlined, size: 42, color: AppColors.orange),
                SizedBox(height: 12),
                Text(
                  'No area tickets yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                SizedBox(height: 6),
                Text(
                  'Report issue tickets for your area will appear here.',
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              itemCount: _tickets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final ticket = _tickets[index];
                final id = ticket['id']?.toString() ?? '';
                final status = ticket['status']?.toString().toUpperCase() ?? 'OPEN';
                final busy = _busyId == id;
                final (label, tone) = switch (status) {
                  'IN_REVIEW' => ('In Review', StatusBadgeTone.amber),
                  'ESCALATED' => ('Escalated to Company Manager', StatusBadgeTone.amber),
                  'RESOLVED' => ('Resolved', StatusBadgeTone.green),
                  'CLOSED' => ('Closed', StatusBadgeTone.neutral),
                  _ => ('Open', StatusBadgeTone.orange),
                };
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusBadge(label: label, tone: tone, preserveLabel: true),
                        const SizedBox(height: 8),
                        Text(
                          ticket['subject']?.toString() ?? 'Issue Ticket',
                          style: AppTextStyles.inputText.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          ticket['description']?.toString() ?? '',
                          style: AppTextStyles.subtitle,
                        ),
                        if (ticket['resolutionNote']?.toString().trim().isNotEmpty == true) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Resolution: ${ticket['resolutionNote']}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                        if (status == 'OPEN') ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => _runAction(
                                      id,
                                      (api) => api.post('${ApiEndpoint.tickets}/$id/claim'),
                                      'Ticket claimed.',
                                    ),
                              child: Text(busy ? 'Claiming…' : 'Claim Ticket'),
                            ),
                          ),
                        ] else if (status == 'IN_REVIEW') ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.orange,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: busy ? null : () => _resolve(id),
                                  child: const Text('Resolve Ticket'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: busy ? null : () => _escalate(id),
                                  child: const Text('Escalate'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
