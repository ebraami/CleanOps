import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_state.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class StaffAuthCubit extends Cubit<StaffAuthState> {
  final StaffAuthRepository repository;
  final TokenStorage tokenStorage;
  int _validationVersion = 0;

  StaffAuthCubit({required this.repository, required this.tokenStorage})
    : super(const StaffAuthState());

  Future<void> validateInviteCode(String code) async {
    final version = ++_validationVersion;
    emit(
      StaffAuthState(
        status: StaffAuthStatus.loading,
        registerStatus: state.registerStatus,
        registerResponse: state.registerResponse,
        registerErrorCode: state.registerErrorCode,
        registerErrorMessage: state.registerErrorMessage,
      ),
    );

    try {
      final response = await repository.validateInviteCode(code);
      if (isClosed || version != _validationVersion) return;

      emit(
        StaffAuthState(
          status: StaffAuthStatus.success,
          inviteCodeResponse: response,
          registerStatus: state.registerStatus,
          registerResponse: state.registerResponse,
          registerErrorCode: state.registerErrorCode,
          registerErrorMessage: state.registerErrorMessage,
        ),
      );
    } on DioException catch (error) {
      if (isClosed || version != _validationVersion) return;
      final parsed = ProblemDetailParser.parse(error);

      emit(
        StaffAuthState(
          status: StaffAuthStatus.failure,
          errorMessage:
              parsed?.detail ?? 'Unable to validate invite code.',
          inviteErrorCode: parsed?.code,
          inviteStatusCode: parsed?.statusCode ?? error.response?.statusCode,
          registerStatus: state.registerStatus,
          registerResponse: state.registerResponse,
          registerErrorCode: state.registerErrorCode,
          registerErrorMessage: state.registerErrorMessage,
        ),
      );
    } catch (_) {
      if (isClosed || version != _validationVersion) return;
      emit(
        StaffAuthState(
          status: StaffAuthStatus.failure,
          errorMessage: 'Something went wrong. Please try again.',
          registerStatus: state.registerStatus,
          registerResponse: state.registerResponse,
          registerErrorCode: state.registerErrorCode,
          registerErrorMessage: state.registerErrorMessage,
        ),
      );
    }
  }

  Future<void> registerStaff(StaffRegisterRequestModel request) async {
    if (state.registerStatus == StaffAuthStatus.loading) return;

    emit(
      StaffAuthState(
        status: state.status,
        inviteCodeResponse: state.inviteCodeResponse,
        errorMessage: state.errorMessage,
        inviteErrorCode: state.inviteErrorCode,
        inviteStatusCode: state.inviteStatusCode,
        registerStatus: StaffAuthStatus.loading,
      ),
    );

    try {
      final response = await repository.registerStaff(request);
      if (isClosed) return;

      if (response.user.role != request.targetRole) {
        emit(
          StaffAuthState(
            status: state.status,
            inviteCodeResponse: state.inviteCodeResponse,
            errorMessage: state.errorMessage,
            inviteErrorCode: state.inviteErrorCode,
            inviteStatusCode: state.inviteStatusCode,
            registerStatus: StaffAuthStatus.failure,
            registerErrorMessage:
                'The registered account role does not match your selection.',
          ),
        );
        return;
      }

      if (response.user.accountStatus != 'PENDING_APPROVAL') {
        emit(
          StaffAuthState(
            status: state.status,
            inviteCodeResponse: state.inviteCodeResponse,
            errorMessage: state.errorMessage,
            inviteErrorCode: state.inviteErrorCode,
            inviteStatusCode: state.inviteStatusCode,
            registerStatus: StaffAuthStatus.failure,
            registerErrorMessage:
                'Unexpected account status. Please contact support.',
          ),
        );
        return;
      }

      await tokenStorage.saveAccessToken(response.accessToken);
      if (isClosed) return;

      emit(
        StaffAuthState(
          status: state.status,
          inviteCodeResponse: state.inviteCodeResponse,
          errorMessage: state.errorMessage,
          inviteErrorCode: state.inviteErrorCode,
          inviteStatusCode: state.inviteStatusCode,
          registerStatus: StaffAuthStatus.success,
          registerResponse: response,
        ),
      );
    } on DioException catch (error) {
      if (isClosed) return;
      final parsed = ProblemDetailParser.parse(error);
      final fieldMsg = (parsed != null && parsed.fieldErrors.isNotEmpty)
          ? parsed.fieldErrors.entries
                .map((e) => '${_friendlyField(e.key)}: ${e.value}')
                .join('\n')
          : null;
      final serverMessage = error.response != null
          ? (fieldMsg ??
                parsed?.detail ??
                'Server error (${error.response?.statusCode}). Please try again.')
          : 'Unable to connect to the server. Please try again.';

      emit(
        StaffAuthState(
          status: state.status,
          inviteCodeResponse: state.inviteCodeResponse,
          errorMessage: state.errorMessage,
          inviteErrorCode: state.inviteErrorCode,
          inviteStatusCode: state.inviteStatusCode,
          registerStatus: StaffAuthStatus.failure,
          registerErrorCode: parsed?.code,
          registerErrorMessage: serverMessage,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        StaffAuthState(
          status: state.status,
          inviteCodeResponse: state.inviteCodeResponse,
          errorMessage: state.errorMessage,
          inviteErrorCode: state.inviteErrorCode,
          inviteStatusCode: state.inviteStatusCode,
          registerStatus: StaffAuthStatus.failure,
          registerErrorMessage: 'Something went wrong. Please try again.',
        ),
      );
    }
  }

  static String _friendlyField(String raw) => switch (raw) {
    'inviteCode' => 'Invite code',
    'targetRole' => 'Role',
    'fullName' => 'Full name',
    'email' => 'Email address',
    'phone' => 'Phone number',
    'password' => 'Password',
    _ => raw,
  };

  void reset() {
    emit(const StaffAuthState());
  }
}
