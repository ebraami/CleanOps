import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:clean_ops/core/widgets/clean_ops_feedback.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_card.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_loading_list.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_resolve_sheet.dart';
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
          .where(
            (t) =>
                TicketType.fromWireValue(t['ticketType']?.toString()) ==
                TicketType.reportIssue,
          )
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
      if (parsed?.detail?.trim().isNotEmpty == true) {
        return parsed!.detail!.trim();
      }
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
    var succeeded = false;
    try {
      await call(api);
      succeeded = true;
    } catch (error) {
      if (mounted) {
        CleanOpsSnackBar.show(
          context,
          _friendlyError(error, 'Ticket action failed.'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    if (succeeded && mounted) {
      CleanOpsSnackBar.show(context, successMessage, isSuccess: true);
      await _load();
    }
  }

  Future<void> _resolve(Map<String, dynamic> ticket) async {
    final api = _api;
    final id = ticket['id']?.toString() ?? '';
    if (api == null || _busyId != null) return;
    final resolved = await showCleanOpsSheet<bool>(
      context,
      builder: (_) => SharedTicketResolveSheet(
        subject: ticket['subject']?.toString() ?? 'Issue Ticket',
        description: ticket['description']?.toString(),
        subtitle: 'Explain how the area issue was resolved.',
        infoText: 'The citizen will see this resolution note.',
        onSubmit: (note) async {
          try {
            await api.post(
              '${ApiEndpoint.tickets}/$id/resolve',
              data: {'resolutionNote': note},
            );
            return null;
          } catch (error) {
            return _friendlyError(error, 'Could not resolve ticket.');
          }
        },
      ),
    );
    if (resolved == true && mounted) {
      CleanOpsSnackBar.show(context, 'Ticket resolved.', isSuccess: true);
      await _load();
    }
  }

  Future<void> _escalate(String id) async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Escalate to Company Manager?',
      message:
          'This ticket will move to your Company Manager queue for resolution.',
      confirmLabel: 'Escalate',
      cancelLabel: 'Cancel',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;
    await _runAction(
      id,
      (api) => api.post('${ApiEndpoint.tickets}/$id/escalate'),
      'Ticket escalated to Company Manager.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SharedTicketLoadingList(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24),
      );
    }
    if (_error != null && _tickets.isEmpty) {
      return Center(
        child: CleanOpsErrorState(
          title: 'Unable to load area tickets',
          message: _error!,
          onRetry: _load,
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.orange,
      onRefresh: _load,
      child: _tickets.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                CleanOpsEmptyState(
                  icon: Icons.confirmation_number_outlined,
                  title: 'No area tickets yet',
                  message:
                      'Report issue tickets for your area will appear here.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              itemCount: _tickets.length + (_error != null ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (_error != null && index == 0) {
                  return CleanOpsErrorState(
                    title: 'Refresh failed',
                    message: _error!,
                    onRetry: _load,
                  );
                }
                final ticket = _tickets[_error != null ? index - 1 : index];
                final id = ticket['id']?.toString() ?? '';
                final status = TicketStatus.fromWireValue(
                  ticket['status']?.toString(),
                );
                final reportId = ticket['reportId']?.toString();
                final createdAt = DateTime.tryParse(
                  ticket['createdAt']?.toString() ?? '',
                )?.toLocal();
                final resolvedAt = DateTime.tryParse(
                  ticket['resolvedAt']?.toString() ?? '',
                )?.toLocal();
                final busy = _busyId == id;

                Widget? footer;
                if (status == TicketStatus.open) {
                  footer = SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton(
                      onPressed: busy || _busyId != null
                          ? null
                          : () => _runAction(
                              id,
                              (api) =>
                                  api.post('${ApiEndpoint.tickets}/$id/claim'),
                              'Ticket claimed.',
                            ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.navy,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(busy ? 'Claiming…' : 'Claim Ticket'),
                    ),
                  );
                } else if (status == TicketStatus.inReview) {
                  footer = Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.orange,
                              foregroundColor: AppColors.navyDeep,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: busy || _busyId != null
                                ? null
                                : () => _resolve(ticket),
                            child: const Text(
                              'Resolve Ticket',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            onPressed: busy || _busyId != null
                                ? null
                                : () => _escalate(id),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Escalate'),
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return SharedTicketCard(
                  type: TicketType.reportIssue,
                  status: status,
                  subject: ticket['subject']?.toString() ?? 'Issue Ticket',
                  description: ticket['description']?.toString() ?? '',
                  linkedReportTitle: reportId?.isNotEmpty == true
                      ? 'Report #${reportId!.length > 8 ? reportId.substring(0, 8) : reportId}'
                      : null,
                  resolutionNote: ticket['resolutionNote']?.toString(),
                  timestampLabel: resolvedAt != null
                      ? formatRelativeTime(resolvedAt, prefix: 'Resolved')
                      : (createdAt != null
                            ? formatRelativeTime(createdAt, prefix: 'Created')
                            : 'Recently'),
                  footer: footer,
                );
              },
            ),
    );
  }
}
