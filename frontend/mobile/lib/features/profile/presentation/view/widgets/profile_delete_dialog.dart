import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/confirm_modal.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_state.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Shows the delete-account confirmation modal and keeps it open with loading
/// and inline error feedback until `DELETE /api/v1/users/me` finishes.
Future<void> showProfileDeleteDialog(
  BuildContext context, {
  required VoidCallback onConfirm,
  DeleteAccountCubit? deleteCubit,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: AppColors.modalOverlay,
    builder: (dialogContext) {
      if (deleteCubit == null) {
        return ConfirmModal(
          title: l10n.deleteAccountTitle,
          message: l10n.deleteAccountMessage,
          confirmLabel: l10n.deleteMyAccount,
          cancelLabel: l10n.cancel,
          onConfirm: () {
            Navigator.of(dialogContext).pop();
            onConfirm();
          },
        );
      }

      return BlocProvider<DeleteAccountCubit>.value(
        value: deleteCubit,
        child: BlocConsumer<DeleteAccountCubit, DeleteAccountState>(
          listener: (_, state) {
            if (state.status == DeleteAccountStatus.success &&
                Navigator.of(dialogContext).canPop()) {
              Navigator.of(dialogContext).pop();
            }
          },
          builder: (_, state) {
            final isLoading = state.status == DeleteAccountStatus.loading;
            final err = state.status == DeleteAccountStatus.failure
                ? (state.errorMessage ??
                      'Unable to delete your account. Please try again.')
                : null;
            return ConfirmModal(
              title: l10n.deleteAccountTitle,
              message: l10n.deleteAccountMessage,
              confirmLabel: l10n.deleteMyAccount,
              cancelLabel: l10n.cancel,
              isLoading: isLoading,
              loadingLabel: 'Deleting…',
              errorMessage: err,
              onConfirm: isLoading ? null : onConfirm,
            );
          },
        ),
      );
    },
  );
}
