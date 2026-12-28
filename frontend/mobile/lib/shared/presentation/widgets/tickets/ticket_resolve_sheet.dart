import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/utils/format_utils.dart';
import 'package:flutter/material.dart';

/// Shared bottom sheet for resolving a ticket (used by Ops Manager & Company Manager).
/// Owns and disposes its TextEditingController cleanly and blocks dismissal while submitting.
class SharedTicketResolveSheet extends StatefulWidget {
  const SharedTicketResolveSheet({
    required this.subject,
    required this.onSubmit,
    this.description,
    this.subtitle =
        'Provide a resolution note explaining how this issue was resolved.',
    this.infoText = 'The reporter will see this resolution note.',
    super.key,
  });

  final String subject;
  final String? description;
  final String subtitle;
  final String infoText;
  final Future<String?> Function(String resolutionNote) onSubmit;

  @override
  State<SharedTicketResolveSheet> createState() =>
      _SharedTicketResolveSheetState();
}

class _SharedTicketResolveSheetState extends State<SharedTicketResolveSheet> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final error = await widget.onSubmit(_noteController.text.trim());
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
                    const SizedBox(height: 16),
                    Text('Resolve Ticket', style: AppTextStyles.modalTitle),
                    const SizedBox(height: 6),
                    Text(widget.subtitle, style: AppTextStyles.modalBody),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.inputBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.subject,
                            style: AppTextStyles.inputText.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          if (widget.description?.trim().isNotEmpty == true) ...[
                            const SizedBox(height: 4),
                            Text(
                              widget.description!.trim(),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'RESOLUTION NOTE · REQUIRED',
                      style: AppTextStyles.sectionLabel,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _noteController,
                      enabled: !_submitting,
                      minLines: 4,
                      maxLines: 5,
                      maxLength: FieldLimits.resolutionNoteMax,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Describe how this issue was resolved…',
                        hintStyle: AppTextStyles.inputPlaceholder,
                        filled: true,
                        fillColor: const Color(0xFFFAFBFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.orange,
                            width: 1.5,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.isEmpty) {
                          return 'Resolution note is required.';
                        }
                        if (t.length > FieldLimits.resolutionNoteMax) {
                          return 'Resolution note must be ${FieldLimits.resolutionNoteMax} characters or less.';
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
                        child: Text(
                          _error!,
                          style: AppTextStyles.helperError,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.infoText,
                            style: AppTextStyles.caption,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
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
                        child: _submitting
                            ? const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.navyDeep,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Resolving…',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyDeep,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Resolve Ticket',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navyDeep,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: TextButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(false),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _submitting
                                ? AppColors.muted.withValues(alpha: 0.6)
                                : AppColors.textSecondary,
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
