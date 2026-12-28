import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class DioConsumer implements ApiConsumer {
  final Dio dio;
  final TokenStorage tokenStorage;
  VoidCallback? onUnauthorized;
  bool _handlingUnauthorized = false;

  DioConsumer({
    Dio? dio,
    TokenStorage? tokenStorage,
    this.onUnauthorized,
  }) : dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: ApiEndpoint.baseUrl,
               connectTimeout: ApiEndpoint.connectTimeout,
               receiveTimeout: ApiEndpoint.receiveTimeout,
               sendTimeout: ApiEndpoint.connectTimeout,
               headers: {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ),
       tokenStorage = tokenStorage ?? const TokenStorage() {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (_isPublicEndpoint(options.path)) {
            options.headers.remove('Authorization');
            handler.next(options);
            return;
          }

          try {
            final token = await this.tokenStorage.getAccessToken();

            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          } catch (error) {
            handler.reject(DioException(requestOptions: options, error: error));
            return;
          }

          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 &&
              !_isPublicEndpoint(error.requestOptions.path) &&
              !_handlingUnauthorized) {
            _handlingUnauthorized = true;
            try {
              await this.tokenStorage.deleteAccessToken();
              onUnauthorized?.call();
            } finally {
              Future<void>.microtask(() => _handlingUnauthorized = false);
            }
          }

          handler.next(error);
        },
      ),
    );
  }

  static bool _isPublicEndpoint(String path) {
    return path == ApiEndpoint.login ||
        path == ApiEndpoint.googleAuth ||
        path == ApiEndpoint.forgotPassword ||
        path == ApiEndpoint.verifyResetCode ||
        path == ApiEndpoint.resetPassword ||
        path == ApiEndpoint.registerCitizen ||
        path == ApiEndpoint.registerCompanyApplication ||
        path == ApiEndpoint.validateInviteCode ||
        path == ApiEndpoint.registerStaff;
  }

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) {
    return dio.get(path, queryParameters: queryParameters);
  }

  @override
  Future<Response> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return dio.post(path, data: data, queryParameters: queryParameters);
  }

  @override
  Future<Response> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return dio.put(path, data: data, queryParameters: queryParameters);
  }

  @override
  Future<Response> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return dio.patch(path, data: data, queryParameters: queryParameters);
  }

  @override
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return dio.delete(path, data: data, queryParameters: queryParameters);
  }
}
