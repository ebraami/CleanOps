import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/confirm_modal_actions.dart';
import 'package:clean_ops/core/widgets/confirm_modal_icon.dart';
import 'package:flutter/material.dart';

class ConfirmModal extends StatelessWidget {
  const ConfirmModal({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel = 'Cancel',
    this.isDestructive = true,
    this.isLoading = false,
    this.loadingLabel = 'Deleting…',
    this.errorMessage,
    super.key,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool isDestructive;
  final VoidCallback? onConfirm;
  final bool isLoading;
  final String loadingLabel;
  final String? errorMessage;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Cancel',
    bool isDestructive = true,
  }) => showDialog<bool>(
    context: context,
    barrierColor: AppColors.modalOverlay,
    builder: (dialogContext) => ConfirmModal(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      isDestructive: isDestructive,
      onConfirm: () => Navigator.of(dialogContext).pop(true),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !isLoading,
      child: Dialog(
        backgroundColor: AppColors.surface,
        elevation: 16,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 326,
            maxHeight: MediaQuery.sizeOf(context).height * .8,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConfirmModalIcon(isDestructive: isDestructive),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.modalTitle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.modalBody,
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.helperError,
                    ),
                  ],
                  const SizedBox(height: 30),
                  ConfirmModalActions(
                    confirmLabel: confirmLabel,
                    cancelLabel: cancelLabel,
                    isDestructive: isDestructive,
                    isLoading: isLoading,
                    loadingLabel: loadingLabel,
                    onConfirm: onConfirm,
                    onCancel: isLoading
                        ? () {}
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
