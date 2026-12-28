import 'package:clean_ops/core/errors/auth_banner_content.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:equatable/equatable.dart';

enum AuthLoginStatus { initial, loading, success, failure }

class AuthLoginState extends Equatable {
  const AuthLoginState({
    this.status = AuthLoginStatus.initial,
    this.banner,
    this.loginResponse,
    this.isGoogleLoading = false,
    this.rateLimitSecondsRemaining = 0,
  });

  final AuthLoginStatus status;
  final AuthBannerContent? banner;
  final CitizenRegisterResponseModel? loginResponse;
  final bool isGoogleLoading;
  final int rateLimitSecondsRemaining;

  bool get isLoading => status == AuthLoginStatus.loading;

  bool get isSuccess => status == AuthLoginStatus.success;

  bool get isRateLimited => rateLimitSecondsRemaining > 0;

  @override
  List<Object?> get props => [
    status,
    banner?.title,
    banner?.message,
    banner?.type,
    loginResponse,
    isGoogleLoading,
    rateLimitSecondsRemaining,
  ];
}
