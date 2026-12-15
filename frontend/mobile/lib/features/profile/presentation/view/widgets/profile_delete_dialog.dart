import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

Future<void> showProfileDeleteDialog(BuildContext context, {required VoidCallback onConfirm}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.modalOverlay,
    builder: (dialogContext) => ConfirmModal(
      title: l10n.deleteAccountTitle,
      message: l10n.deleteAccountMessage,
      confirmLabel: l10n.deleteMyAccount,
      cancelLabel: l10n.cancel,
      onConfirm: () {
        Navigator.of(dialogContext).pop();
        onConfirm();
      },
    ),
  );
}