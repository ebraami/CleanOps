import 'package:equatable/equatable.dart';

enum DeleteAccountStatus { initial, loading, success, failure }

class DeleteAccountState extends Equatable {
  final DeleteAccountStatus status;
  final String? errorMessage;

  const DeleteAccountState({
    this.status = DeleteAccountStatus.initial,
    this.errorMessage,
  });

  @override
  List<Object?> get props => [status, errorMessage];
}
