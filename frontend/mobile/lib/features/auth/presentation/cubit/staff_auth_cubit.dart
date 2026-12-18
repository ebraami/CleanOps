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

  StaffAuthCubit({required this.repository, required this.tokenStorage})
    : super(const StaffAuthState());

  Future<void> validateInviteCode(String code) async {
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

      await tokenStorage.saveAccessToken(response.accessToken);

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
      final parsed = ProblemDetailParser.parse(error);

      emit(
        StaffAuthState(
          status: state.status,
          inviteCodeResponse: state.inviteCodeResponse,
          errorMessage: state.errorMessage,
          inviteErrorCode: state.inviteErrorCode,
          inviteStatusCode: state.inviteStatusCode,
          registerStatus: StaffAuthStatus.failure,
          registerErrorCode: parsed?.code,
          registerErrorMessage:
              parsed?.detail ?? 'Unable to register. Please try again.',
        ),
      );
    } catch (_) {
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

  void reset() {
    emit(const StaffAuthState());
  }
}
