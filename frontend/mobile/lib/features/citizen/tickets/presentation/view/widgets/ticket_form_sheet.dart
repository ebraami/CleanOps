import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/primary_button.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:clean_ops/features/citizen/tickets/data/models/citizen_ticket.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_cubit.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/cubit/citizen_tickets_state.dart';
import 'package:clean_ops/features/citizen/tickets/presentation/view/widgets/ticket_badges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class TicketFormSheet extends StatefulWidget {
  const TicketFormSheet({this.ticket, super.key});

  final CitizenTicket? ticket;

  @override
  State<TicketFormSheet> createState() => _TicketFormSheetState();
}

class _TicketFormSheetState extends State<TicketFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _subjectController;
  late final TextEditingController _descriptionController;
  late CitizenTicketType? _ticketType;
  String? _reportId;
  bool _submitting = false;

  bool get _isEditing => widget.ticket != null;

  @override
  void initState() {
    super.initState();
    final hasActiveReports = context
        .read<CitizenTicketsCubit>()
        .state
        .availableReports
        .any((report) => report.status != CitizenReportStatus.cancelled);
    _ticketType =
        widget.ticket?.ticketType ??
        (hasActiveReports
            ? CitizenTicketType.reportIssue
            : CitizenTicketType.generalAppFeedback);
    _reportId = widget.ticket?.reportId;
    _subjectController = TextEditingController(
      text: widget.ticket?.subject ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.ticket?.description ?? '',
    );
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _chooseReport(List<CitizenReport> reports) async {
    if (reports.isEmpty) return;
    final id = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .65,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Text('Select a report', style: AppTextStyles.modalTitle),
              ),
              for (final report in reports)
                ListTile(
                  title: Text(report.displayTitle),
                  subtitle: Text(report.status.displayLabel),
                  onTap: () => Navigator.of(context).pop(report.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null && mounted) setState(() => _reportId = id);
  }

  Future<void> _submit(CitizenTicketsCubit cubit) async {
    if (_submitting) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    setState(() => _submitting = true);
    try {
      final success = _isEditing
          ? await cubit.updateTicket(
              id: widget.ticket!.id,
              subject: _subjectController.text,
              description: _descriptionController.text,
            )
          : await cubit.createTicket(
              ticketType: _ticketType,
              reportId: _reportId,
              subject: _subjectController.text,
              description: _descriptionController.text,
            );
      if (success && mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CitizenTicketsCubit, CitizenTicketsState>(
    builder: (context, state) {
      final cubit = context.read<CitizenTicketsCubit>();
      final activeReports = state.availableReports
          .where((report) => report.status != CitizenReportStatus.cancelled)
          .toList(growable: false);
      final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
      return PopScope(
        canPop: !_submitting,
        child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .9,
            ),
            child: SingleChildScrollView(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 16,
                      offset: Offset(0, -8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Align(
                        alignment: Alignment.center,
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _isEditing ? 'Edit Ticket' : 'New Ticket',
                              style: AppTextStyles.modalTitle,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: _submitting
                                ? null
                                : () => Navigator.of(context).pop(),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFEEF2F8),
                            ),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_isEditing) ...[
                        const _FieldLabel('TICKET TYPE · CANNOT BE CHANGED'),
                        const SizedBox(height: 8),
                        TicketTypeBadge(type: _ticketType!),
                        if (_ticketType == CitizenTicketType.reportIssue) ...[
                          const SizedBox(height: 14),
                          const _FieldLabel('LINKED REPORT'),
                          const SizedBox(height: 8),
                          _ReadOnlyValue(
                            text: _reportTitle(
                              state.availableReports,
                              _reportId,
                            ),
                            icon: Icons.link,
                          ),
                        ],
                        const SizedBox(height: 14),
                      ] else ...[
                        const _FieldLabel('TICKET TYPE · REQUIRED'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _TicketTypeChoice(
                                type: CitizenTicketType.reportIssue,
                                selected:
                                    _ticketType ==
                                    CitizenTicketType.reportIssue,
                                onTap: _submitting
                                    ? null
                                    : () => setState(() {
                                        _ticketType =
                                            CitizenTicketType.reportIssue;
                                      }),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _TicketTypeChoice(
                                type: CitizenTicketType.generalAppFeedback,
                                selected:
                                    _ticketType ==
                                    CitizenTicketType.generalAppFeedback,
                                onTap: _submitting
                                    ? null
                                    : () => setState(() {
                                        _ticketType = CitizenTicketType
                                            .generalAppFeedback;
                                        _reportId = null;
                                      }),
                              ),
                            ),
                          ],
                        ),
                        if (_ticketType == CitizenTicketType.reportIssue) ...[
                          const SizedBox(height: 14),
                          const _FieldLabel('LINKED REPORT · REQUIRED'),
                          const SizedBox(height: 8),
                          FormField<String>(
                            initialValue: _reportId,
                            validator: (_) =>
                                cubit.validateReportId(_ticketType, _reportId),
                            builder: (field) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  onTap: _submitting || activeReports.isEmpty
                                      ? null
                                      : () async {
                                          await _chooseReport(activeReports);
                                          field.didChange(_reportId);
                                        },
                                  borderRadius: BorderRadius.circular(18),
                                  child: _ReadOnlyValue(
                                    text: activeReports.isEmpty
                                        ? 'No reports available'
                                        : _reportTitle(
                                            activeReports,
                                            _reportId,
                                          ),
                                    icon: Icons.keyboard_arrow_down,
                                    enabled: activeReports.isNotEmpty,
                                  ),
                                ),
                                if (activeReports.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 12,
                                      top: 6,
                                    ),
                                    child: Text(
                                      'Submit a waste report first, or choose App Issue / General Feedback.',
                                      style: AppTextStyles.helperMuted,
                                    ),
                                  ),
                                if (field.errorText != null)
                                  _FieldError(field.errorText!),
                              ],
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
                      const _FieldLabel('SUBJECT · 3–200 CHARACTERS'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _subjectController,
                        enabled: !_submitting,
                        maxLength: 200,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        validator: (value) =>
                            cubit.validateSubject(value ?? ''),
                        decoration: _inputDecoration(
                          hint: 'Short summary of the problem',
                        ).copyWith(errorMaxLines: 2),
                        buildCounter:
                            (
                              context, {
                              required currentLength,
                              maxLength,
                              required isFocused,
                            }) => Text(
                              '$currentLength/200',
                              style: AppTextStyles.helperMuted,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const _FieldLabel('DESCRIPTION · REQUIRED'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _descriptionController,
                        enabled: !_submitting,
                        maxLength: 5000,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.newline,
                        validator: (value) =>
                            cubit.validateDescription(value ?? ''),
                        decoration: _inputDecoration(
                          hint: 'Describe what happened',
                        ).copyWith(errorMaxLines: 2),
                        buildCounter:
                            (
                              context, {
                              required currentLength,
                              maxLength,
                              required isFocused,
                            }) => Text(
                              '$currentLength/5000',
                              style: AppTextStyles.helperMuted,
                            ),
                      ),
                      if (state.errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          state.errorMessage!,
                          style: AppTextStyles.helperError,
                          textAlign: TextAlign.start,
                        ),
                      ],
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: _isEditing ? 'Save Changes' : 'Submit Ticket',
                        onPressed: _submitting || state.isBusy
                            ? null
                            : () => _submit(cubit),
                        isLoading: _submitting,
                        loadingLabel: _isEditing ? 'Saving…' : 'Submitting…',
                      ),
                    ],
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

  String _reportTitle(List<CitizenReport> reports, String? id) {
    if (id == null) return 'Select one of your reports';
    for (final report in reports) {
      if (report.id == id) return report.displayTitle;
    }
    return 'Linked waste report';
  }

  InputDecoration _inputDecoration({required String hint}) => InputDecoration(
    hintText: hint,
    hintStyle: AppTextStyles.inputPlaceholder,
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.inputBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.error, width: 1.5),
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: AppTextStyles.sectionLabel,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
  );
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12, top: 6),
    child: Text(message, style: AppTextStyles.helperError),
  );
}

class _ReadOnlyValue extends StatelessWidget {
  const _ReadOnlyValue({
    required this.text,
    required this.icon,
    this.enabled = true,
  });

  final String text;
  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 54),
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFEEF2F8),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.inputText.copyWith(
              color: enabled ? AppColors.textSecondary : AppColors.placeholder,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 18, color: AppColors.muted),
      ],
    ),
  );
}

class _TicketTypeChoice extends StatelessWidget {
  const _TicketTypeChoice({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final CitizenTicketType type;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isReport = type == CitizenTicketType.reportIssue;
    return Semantics(
      button: true,
      selected: selected,
      label: isReport
          ? 'Issue with a Waste Report'
          : 'App Issue / General Feedback',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF4E8) : AppColors.surface,
            border: Border.all(
              color: selected ? AppColors.orange : AppColors.border,
              width: selected ? 2 : 1.5,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isReport
                          ? 'Issue with a Waste Report'
                          : 'App Issue / General Feedback',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isReport
                          ? 'Routed to Company / Ops'
                          : 'Routed to Platform Admin',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.helperMuted.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 18,
                color: selected ? AppColors.orange : AppColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
