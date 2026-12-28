import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:clean_ops/shared/domain/models/ticket_enums.dart';
import 'package:clean_ops/shared/presentation/widgets/tickets/ticket_badges.dart';
import 'package:flutter/material.dart';

/// Shared feedback ticket form sheet (used by Field Crew) that owns and disposes
/// its controllers cleanly and guards async submit with PopScope + mounted checks.
class SharedFeedbackTicketSheet extends StatefulWidget {
  const SharedFeedbackTicketSheet({
    required this.onSubmit,
    this.initialSubject = '',
    this.initialDescription = '',
    this.isEditing = false,
    super.key,
  });

  final String initialSubject;
  final String initialDescription;
  final bool isEditing;
  final Future<String?> Function(String subject, String description) onSubmit;

  @override
  State<SharedFeedbackTicketSheet> createState() =>
      _SharedFeedbackTicketSheetState();
}

class _SharedFeedbackTicketSheetState extends State<SharedFeedbackTicketSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _subjectController = TextEditingController(
    text: widget.initialSubject,
  );
  late final _descriptionController = TextEditingController(
    text: widget.initialDescription,
  );
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final error = await widget.onSubmit(
      _subjectController.text.trim(),
      _descriptionController.text.trim(),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _submitting = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !_submitting,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: true,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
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
                            widget.isEditing ? 'Edit Ticket' : 'New Ticket',
                            style: AppTextStyles.modalTitle,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: _submitting
                              ? null
                              : () => Navigator.of(context).pop(false),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFEEF2F8),
                          ),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const SharedTicketTypeBadge(
                          type: TicketType.generalAppFeedback,
                        ),
                        Text(
                          'Routed to Platform Admin',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'SUBJECT · ${FieldLimits.ticketSubjectMin}–${FieldLimits.ticketSubjectMax} CHARACTERS',
                      style: AppTextStyles.sectionLabel,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _subjectController,
                      enabled: !_submitting,
                      maxLength: FieldLimits.ticketSubjectMax,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        hintText: 'Short summary of the problem',
                        hintStyle: AppTextStyles.inputPlaceholder,
                        errorMaxLines: 2,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.length < FieldLimits.ticketSubjectMin ||
                            t.length > FieldLimits.ticketSubjectMax) {
                          return 'Enter a subject (${FieldLimits.ticketSubjectMin}–${FieldLimits.ticketSubjectMax} characters).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'DESCRIPTION · REQUIRED',
                      style: AppTextStyles.sectionLabel,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _descriptionController,
                      enabled: !_submitting,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: FieldLimits.ticketDescriptionMax,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Describe what happened',
                        hintStyle: AppTextStyles.inputPlaceholder,
                        errorMaxLines: 2,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.length < FieldLimits.ticketDescriptionMin) {
                          return 'Enter at least ${FieldLimits.ticketDescriptionMin} characters.';
                        }
                        if (t.length > FieldLimits.ticketDescriptionMax) {
                          return 'Description must be ${FieldLimits.ticketDescriptionMax} characters or less.';
                        }
                        return null;
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.errorFill,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(_error!, style: AppTextStyles.helperError),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.orange,
                          foregroundColor: AppColors.navyDeep,
                          disabledBackgroundColor: AppColors.orange.withValues(
                            alpha: 0.78,
                          ),
                          disabledForegroundColor: AppColors.navyDeep,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          _submitting
                              ? (widget.isEditing ? 'Saving…' : 'Submitting…')
                              : (widget.isEditing
                                    ? 'Save Changes'
                                    : 'Submit Ticket'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navyDeep,
                          ),
                        ),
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
  }
}
