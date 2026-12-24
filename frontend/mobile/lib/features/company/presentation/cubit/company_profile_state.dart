import 'package:equatable/equatable.dart';

import '../../data/models/company_profile.dart';

enum CompanyProfileStatus { initial, loading, success, failure }

class CompanyProfileState extends Equatable {
  const CompanyProfileState({
    this.status = CompanyProfileStatus.initial,
    this.profile,
    this.isSaving = false,
    this.isRegeneratingInviteCode = false,
    this.errorCode,
    this.errorMessage,
    this.successMessage,
  });

  final CompanyProfileStatus status;
  final CompanyProfile? profile;

  final bool isSaving;
  final bool isRegeneratingInviteCode;

  final String? errorCode;
  final String? errorMessage;
  final String? successMessage;

  bool get hasProfile => profile != null;

  bool get hasCapacityError => errorCode == 'CAPACITY_EXCEEDED';

  bool get isLoading => status == CompanyProfileStatus.loading;

  CompanyProfileState copyWith({
    CompanyProfileStatus? status,
    CompanyProfile? profile,
    bool? isSaving,
    bool? isRegeneratingInviteCode,
    String? errorCode,
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
    bool clearSuccessMessage = false,
  }) {
    return CompanyProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      isSaving: isSaving ?? this.isSaving,
      isRegeneratingInviteCode:
          isRegeneratingInviteCode ?? this.isRegeneratingInviteCode,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearSuccessMessage
          ? null
          : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    profile,
    isSaving,
    isRegeneratingInviteCode,
    errorCode,
    errorMessage,
    successMessage,
  ];
}
