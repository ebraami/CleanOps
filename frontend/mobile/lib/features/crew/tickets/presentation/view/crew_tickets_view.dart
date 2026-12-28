import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:clean_ops/core/widgets/clean_ops_feedback.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_card.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_feedback_form_sheet.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_loading_list.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Field Crew Support Tickets screen (CREW_UI_SPEC Screen 27, #144).
/// Locked strictly to GENERAL_APP_FEEDBACK tickets.
class CrewTicketsView extends StatefulWidget {
  const CrewTicketsView({this.apiConsumer, super.key});

  final ApiConsumer? apiConsumer;

  @override
  State<CrewTicketsView> createState() => _CrewTicketsViewState();
}

class _CrewTicketsViewState extends State<CrewTicketsView> {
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
          _error = _friendlyError(error, 'Could not load your tickets.');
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

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final api = _api;
    if (api == null || _busyId != null) return;
    final saved = await showCleanOpsSheet<bool>(
      context,
      builder: (_) => SharedFeedbackTicketSheet(
        isEditing: existing != null,
        initialSubject: existing?['subject']?.toString() ?? '',
        initialDescription: existing?['description']?.toString() ?? '',
        onSubmit: (subject, description) async {
          try {
            if (existing == null) {
              await api.post(
                ApiEndpoint.tickets,
                data: {
                  'ticketType': TicketType.generalAppFeedback.wireValue,
                  'subject': subject,
                  'description': description,
                },
              );
            } else {
              await api.patch(
                '${ApiEndpoint.tickets}/${existing['id']}',
                data: {'subject': subject, 'description': description},
              );
            }
            return null;
          } catch (err) {
            return _friendlyError(err, 'Could not save ticket.');
          }
        },
      ),
    );
    if (saved == true && mounted) {
      CleanOpsSnackBar.show(
        context,
        existing == null ? 'Ticket submitted.' : 'Ticket updated.',
        isSuccess: true,
      );
      await _load();
    }
  }

  Future<void> _runTicketAction(
    String id,
    Future<void> Function(ApiConsumer api) call,
    String successMessage,
    String errorFallback,
  ) async {
    final api = _api;
    if (api == null || _busyId != null) return;
    setState(() => _busyId = id);
    var succeeded = false;
    try {
      await call(api);
      succeeded = true;
    } catch (err) {
      if (mounted) {
        CleanOpsSnackBar.show(
          context,
          _friendlyError(err, errorFallback),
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

  Future<void> _deleteTicket(String id) async {
    final ok = await ConfirmModal.show(
      context,
      title: 'Delete ticket?',
      message: 'This open feedback ticket will be cancelled.',
      confirmLabel: 'Delete Ticket',
      cancelLabel: 'Keep',
    );
    if (ok != true || !mounted) return;
    await _runTicketAction(
      id,
      (api) => api.delete('${ApiEndpoint.tickets}/$id'),
      'Ticket deleted.',
      'Could not delete ticket.',
    );
  }

  Future<void> _confirmResolution(String id, {required bool confirmed}) async {
    final ok = await ConfirmModal.show(
      context,
      title: confirmed ? 'Confirm resolution?' : 'Reopen this ticket?',
      message: confirmed
          ? 'This ticket will be marked as closed.'
          : 'The ticket will return to review so Platform Admin can re-check it.',
      confirmLabel: confirmed ? 'Confirm Resolution' : 'Reopen Ticket',
      cancelLabel: confirmed ? 'Keep Open' : 'Cancel',
      isDestructive: false,
    );
    if (ok != true || !mounted) return;
    await _runTicketAction(
      id,
      (api) => api.post(
        '${ApiEndpoint.tickets}/$id/confirm',
        data: {'confirmed': confirmed},
      ),
      confirmed ? 'Resolution confirmed.' : 'Ticket reopened for review.',
      confirmed
          ? 'Could not confirm resolution.'
          : 'Could not reopen ticket.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: CleanOpsPageHeader(
              title: 'Support & Tickets',
              subtitle: 'App issues & general feedback',
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: AppColors.navyDeep,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                    textStyle: AppTextStyles.caption.copyWith(
                      color: AppColors.navyDeep,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: _busyId != null ? null : () => _openForm(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text(
                    'New Ticket',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const SharedTicketLoadingList(
                    padding: EdgeInsets.fromLTRB(24, 4, 24, 24),
                  )
                : _error != null
                ? Center(
                    child: CleanOpsErrorState(
                      title: 'Unable to load tickets',
                      message: _error!,
                      onRetry: _load,
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.orange,
                    onRefresh: _load,
                    child: _tickets.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              CleanOpsEmptyState(
                                icon: Icons.confirmation_number_outlined,
                                title: 'No tickets yet',
                                message:
                                    'Report app bugs or send general feedback to Platform Admin.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                            itemCount: _tickets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final ticket = _tickets[index];
                              final id = ticket['id']?.toString() ?? '';
                              final type = TicketType.fromWireValue(
                                ticket['ticketType']?.toString(),
                              );
                              final status = TicketStatus.fromWireValue(
                                ticket['status']?.toString(),
                              );
                              final createdAt = DateTime.tryParse(
                                ticket['createdAt']?.toString() ?? '',
                              )?.toLocal();
                              final resolvedAt = DateTime.tryParse(
                                ticket['resolvedAt']?.toString() ?? '',
                              )?.toLocal();
                              final resolutionNote =
                                  ticket['resolutionNote']?.toString();
                              final busy = _busyId == id;

                              Widget? footer;
                              if (status == TicketStatus.open) {
                                footer = Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: busy || _busyId != null
                                          ? null
                                          : () => _openForm(existing: ticket),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.orangeText,
                                      ),
                                      child: const Text('Edit'),
                                    ),
                                    TextButton(
                                      onPressed: busy || _busyId != null
                                          ? null
                                          : () => _deleteTicket(id),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                      ),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                );
                              } else if (status == TicketStatus.resolved) {
                                footer = Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      height: 48,
                                      child: FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.orange,
                                          foregroundColor: AppColors.navyDeep,
                                          shape: const StadiumBorder(),
                                        ),
                                        onPressed: busy || _busyId != null
                                            ? null
                                            : () => _confirmResolution(
                                                id,
                                                confirmed: true,
                                              ),
                                        child: Text(
                                          busy
                                              ? 'Working…'
                                              : 'Confirm Resolution',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      height: 44,
                                      child: OutlinedButton(
                                        onPressed: busy || _busyId != null
                                            ? null
                                            : () => _confirmResolution(
                                                id,
                                                confirmed: false,
                                              ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.navy,
                                          shape: const StadiumBorder(),
                                        ),
                                        child: const Text(
                                          'Not Resolved / Reopen',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }

                              return SharedTicketCard(
                                type: type,
                                status: status,
                                subject: ticket['subject']?.toString() ?? '',
                                description:
                                    ticket['description']?.toString() ?? '',
                                resolutionNote: resolutionNote,
                                timestampLabel: resolvedAt != null
                                    ? formatRelativeTime(
                                        resolvedAt,
                                        prefix: 'Resolved',
                                      )
                                    : (createdAt != null
                                          ? formatRelativeTime(
                                              createdAt,
                                              prefix: 'Created',
                                            )
                                          : 'Recently'),
                                footer: footer,
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    ),
  );
}
