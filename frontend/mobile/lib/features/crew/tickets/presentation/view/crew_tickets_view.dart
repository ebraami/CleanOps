import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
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
    setState(() {
      _loading = _tickets.isEmpty;
      _error = null;
    });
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
      if (parsed?.detail?.trim().isNotEmpty == true) return parsed!.detail!.trim();
    }
    return fallback;
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final api = _api;
    if (api == null) return;
    final subjectCtrl = TextEditingController(
      text: existing?['subject']?.toString() ?? '',
    );
    final descCtrl = TextEditingController(
      text: existing?['description']?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();
    var submitting = false;
    String? modalError;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          top: true,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              20,
              24,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? 'New Feedback Ticket' : 'Edit Ticket',
                      style: AppTextStyles.modalTitle,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'App Issue / General Feedback (routed to Platform Admin)',
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: subjectCtrl,
                      enabled: !submitting,
                      maxLength: 200,
                      decoration: const InputDecoration(
                        labelText: 'Subject',
                        border: OutlineInputBorder(),
                        errorMaxLines: 2,
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.length < 3 || t.length > 200) {
                          return 'Enter a subject (3–200 characters).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      enabled: !submitting,
                      maxLines: 4,
                      maxLength: 5000,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        border: OutlineInputBorder(),
                        errorMaxLines: 2,
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.length < 5) {
                          return 'Enter at least 5 characters.';
                        }
                        return null;
                      },
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 8),
                      Text(modalError!, style: AppTextStyles.helperError),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setModalState(() {
                                submitting = true;
                                modalError = null;
                              });
                              try {
                                if (existing == null) {
                                  await api.post(
                                    ApiEndpoint.tickets,
                                    data: {
                                      'ticketType': 'GENERAL_APP_FEEDBACK',
                                      'subject': subjectCtrl.text.trim(),
                                      'description': descCtrl.text.trim(),
                                    },
                                  );
                                } else {
                                  await api.patch(
                                    '${ApiEndpoint.tickets}/${existing['id']}',
                                    data: {
                                      'subject': subjectCtrl.text.trim(),
                                      'description': descCtrl.text.trim(),
                                    },
                                  );
                                }
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                await _load();
                              } catch (err) {
                                setModalState(() {
                                  submitting = false;
                                  modalError = _friendlyError(
                                    err,
                                    'Could not save ticket.',
                                  );
                                });
                              }
                            },
                      child: Text(
                        submitting
                            ? 'Saving…'
                            : (existing == null ? 'Submit Ticket' : 'Save Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    subjectCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteTicket(String id) async {
    final api = _api;
    if (api == null) return;
    final ok = await ConfirmModal.show(
      context,
      title: 'Delete ticket?',
      message: 'This open feedback ticket will be cancelled.',
      confirmLabel: 'Delete Ticket',
      cancelLabel: 'Keep',
    );
    if (ok != true || !mounted) return;
    try {
      await api.delete('${ApiEndpoint.tickets}/$id');
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Ticket deleted.')),
      );
      await _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(_friendlyError(err, 'Could not delete ticket.'))),
      );
    }
  }

  Future<void> _confirmResolution(String id) async {
    final api = _api;
    if (api == null) return;
    final ok = await ConfirmModal.show(
      context,
      title: 'Confirm resolution?',
      message: 'This ticket will be marked as closed.',
      confirmLabel: 'Confirm Resolution',
      cancelLabel: 'Keep Open',
      isDestructive: false,
    );
    if (ok != true || !mounted) return;
    try {
      await api.post(
        '${ApiEndpoint.tickets}/$id/confirm',
        data: {'confirmed': true},
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Resolution confirmed.')),
      );
      await _load();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_friendlyError(err, 'Could not confirm resolution.')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.authGradientBottom,
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Support & Tickets', style: AppTextStyles.screenTitle),
                      const SizedBox(height: 4),
                      Text('App issues & general feedback', style: AppTextStyles.subtitle),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.orange))
                : _error != null
                ? Center(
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
                  )
                : RefreshIndicator(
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
                                'No tickets yet',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Report app bugs or send general feedback to Platform Admin.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                            itemCount: _tickets.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final ticket = _tickets[index];
                              final id = ticket['id']?.toString() ?? '';
                              final status = ticket['status']?.toString().toUpperCase() ?? 'OPEN';
                              final (label, tone) = switch (status) {
                                'IN_REVIEW' => ('In Review', StatusBadgeTone.amber),
                                'RESOLVED' => ('Resolved', StatusBadgeTone.green),
                                'CLOSED' => ('Closed', StatusBadgeTone.neutral),
                                'CANCELLED' => ('Cancelled', StatusBadgeTone.neutral),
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
                                        ticket['subject']?.toString() ?? '',
                                        style: AppTextStyles.inputText.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        ticket['description']?.toString() ?? '',
                                        style: AppTextStyles.subtitle,
                                      ),
                                      if (status == 'OPEN') ...[
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            OutlinedButton(
                                              onPressed: () => _openForm(existing: ticket),
                                              child: const Text('Edit'),
                                            ),
                                            const SizedBox(width: 8),
                                            TextButton(
                                              onPressed: () => _deleteTicket(id),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      ] else if (status == 'RESOLVED') ...[
                                        const SizedBox(height: 10),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: AppColors.orange,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () => _confirmResolution(id),
                                          child: const Text('Confirm Resolution'),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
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
