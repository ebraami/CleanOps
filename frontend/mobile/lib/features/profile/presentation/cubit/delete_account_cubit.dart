import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/profile/domain/repositories/delete_account_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'delete_account_state.dart';

class DeleteAccountCubit extends Cubit<DeleteAccountState> {
  final DeleteAccountRepository repository;
  final TokenStorage tokenStorage;

  DeleteAccountCubit({required this.repository, required this.tokenStorage})
    : super(const DeleteAccountState());

  Future<void> deleteAccount() async {
    if (isClosed || state.status == DeleteAccountStatus.loading) return;
    emit(const DeleteAccountState(status: DeleteAccountStatus.loading));

    try {
      await repository.deleteAccount();

      // Clear the saved JWT only after successful deletion.
      await tokenStorage.deleteAccessToken();
      if (isClosed) return;

      emit(const DeleteAccountState(status: DeleteAccountStatus.success));
    } catch (_) {
      if (isClosed) return;
      emit(
        const DeleteAccountState(
          status: DeleteAccountStatus.failure,
          errorMessage: 'Unable to delete your account. Please try again.',
        ),
      );
    }
  }

  void reset() {
    emit(const DeleteAccountState());
  }
}
