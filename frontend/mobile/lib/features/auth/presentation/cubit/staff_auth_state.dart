import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:equatable/equatable.dart';

enum StaffAuthStatus { initial, loading, success, failure }

class StaffAuthState extends Equatable {
  const StaffAuthState({
    this.status = StaffAuthStatus.initial,
    this.inviteCodeResponse,
    this.errorMessage,
    this.inviteErrorCode,
    this.inviteStatusCode,
    this.registerStatus = StaffAuthStatus.initial,
    this.registerResponse,
    this.registerErrorCode,
    this.registerErrorMessage,
  });

  // Invite Code Validation
  final StaffAuthStatus status;
  final InviteCodeValidationModel? inviteCodeResponse;
  final String? errorMessage;
  final String? inviteErrorCode;
  final int? inviteStatusCode;

  // Staff Registration
  final StaffAuthStatus registerStatus;
  final CitizenRegisterResponseModel? registerResponse;
  final String? registerErrorCode;
  final String? registerErrorMessage;

  @override
  List<Object?> get props => [
    status,
    inviteCodeResponse?.valid,
    inviteCodeResponse?.companyId,
    inviteCodeResponse?.companyName,
    inviteCodeResponse?.remainingOpsManagers,
    inviteCodeResponse?.remainingTeamMembers,
    errorMessage,
    inviteErrorCode,
    inviteStatusCode,
    registerStatus,
    registerResponse?.accessToken,
    registerResponse?.user.id,
    registerResponse?.user.role,
    registerResponse?.user.accountStatus,
    registerErrorCode,
    registerErrorMessage,
  ];
}
