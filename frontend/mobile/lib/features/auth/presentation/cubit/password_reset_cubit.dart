import 'dart:async';

import 'package:clean_ops/features/auth/domain/repositories/password_reset_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PasswordResetCubit extends Cubit<PasswordResetState> {
  PasswordResetCubit({
    required PasswordResetRepository repository,
    String initialEmail = '',
    String? initialResetToken,
    String? initialInfoMessage,
    bool startCooldownOnSuccess = true,
  }) : _repository = repository,
       _startCooldownOnSuccess = startCooldownOnSuccess,
       super(
         PasswordResetState(
           email: initialEmail.trim(),
           resetToken: initialResetToken,
           infoMessage: initialInfoMessage,
         ),
       );

  final PasswordResetRepository _repository;
  final bool _startCooldownOnSuccess;
  Timer? _cooldownTimer;

  void clearMessages() {
    if (isClosed) return;
    if (state.errorMessage == null && !state.isInvalidCode &&
        (state.resendCooldownSeconds > 0 || !state.isRateLimited)) {
      return;
    }
    emit(
      state.copyWith(
        clearError: true,
        isRateLimited: state.resendCooldownSeconds > 0
            ? state.isRateLimited
            : false,
      ),
    );
  }

  Future<bool> requestResetCode(String email) async {
    if (isClosed || state.isLoading || state.resendCooldownSeconds > 0) {
      return false;
    }
    final normalized = email.trim();
    emit(
      state.copyWith(
        status: PasswordResetStatus.loading,
        email: normalized,
        clearError: true,
        clearInfo: true,
        clearResetToken: true,
      ),
    );

    try {
      final message = await _repository.requestResetCode(normalized);
      if (isClosed) return false;

      if (_startCooldownOnSuccess) {
        _startResendCooldown();
      }

      emit(
        state.copyWith(
          status: PasswordResetStatus.codeSent,
          email: normalized,
          infoMessage: message,
          resendCooldownSeconds: _startCooldownOnSuccess ? 60 : 0,
          clearError: true,
        ),
      );
      return true;
    } on PasswordResetException catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          email: normalized,
          errorMessage: error.message,
          isRateLimited: error.isRateLimited,
        ),
      );
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          email: normalized,
          errorMessage: 'Could not send reset code. Please try again.',
        ),
      );
      return false;
    }
  }

  Future<String?> verifyCode({
    required String email,
    required String code,
  }) async {
    final normalizedEmail = email.trim();
    final normalizedCode = code.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(normalizedCode)) {
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          email: normalizedEmail,
          errorMessage: 'Enter the 6-digit verification code sent to your email.',
          isInvalidCode: true,
        ),
      );
      return null;
    }

    emit(
      state.copyWith(
        status: PasswordResetStatus.loading,
        email: normalizedEmail,
        clearError: true,
      ),
    );

    try {
      final token = await _repository.verifyResetCode(
        email: normalizedEmail,
        code: normalizedCode,
      );
      if (isClosed) return token;

      emit(
        state.copyWith(
          status: PasswordResetStatus.codeVerified,
          email: normalizedEmail,
          resetToken: token,
          clearError: true,
        ),
      );
      return token;
    } on PasswordResetException catch (error) {
      if (isClosed) return null;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          email: normalizedEmail,
          errorMessage: error.message,
          isRateLimited: error.isRateLimited,
          isInvalidCode: error.isInvalidCode,
        ),
      );
      return null;
    } catch (_) {
      if (isClosed) return null;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          email: normalizedEmail,
          errorMessage: 'Could not verify code. Please try again.',
        ),
      );
      return null;
    }
  }

  Future<bool> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    emit(
      state.copyWith(
        status: PasswordResetStatus.loading,
        resetToken: resetToken,
        clearError: true,
      ),
    );

    try {
      await _repository.resetPassword(
        resetToken: resetToken,
        newPassword: newPassword,
      );
      if (isClosed) return true;
      _cooldownTimer?.cancel();

      emit(
        state.copyWith(
          status: PasswordResetStatus.success,
          clearError: true,
          clearResetToken: true,
          resendCooldownSeconds: 0,
        ),
      );
      return true;
    } on PasswordResetException catch (error) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          errorMessage: error.message,
          isRateLimited: error.isRateLimited,
          isInvalidCode: error.isInvalidCode,
        ),
      );
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          status: PasswordResetStatus.failure,
          errorMessage: 'Could not update your password. Please try again.',
        ),
      );
      return false;
    }
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    var remaining = 60;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
        return;
      }
      remaining -= 1;
      if (remaining <= 0) {
        timer.cancel();
        emit(state.copyWith(resendCooldownSeconds: 0));
      } else {
        emit(state.copyWith(resendCooldownSeconds: remaining));
      }
    });
  }

  @override
  Future<void> close() {
    _cooldownTimer?.cancel();
    return super.close();
  }
}
