import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:dio/dio.dart';

class DioConsumer implements ApiConsumer {
  final Dio dio;
  final TokenStorage tokenStorage;

  DioConsumer({Dio? dio, TokenStorage? tokenStorage})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiEndpoint.baseUrl,
              connectTimeout: ApiEndpoint.connectTimeout,
              receiveTimeout: ApiEndpoint.receiveTimeout,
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
          final isPublicEndpoint =
              options.path == ApiEndpoint.login ||
              options.path == ApiEndpoint.registerCitizen ||
              options.path == ApiEndpoint.registerCompanyApplication ||
              options.path == ApiEndpoint.validateInviteCode ||
              options.path == ApiEndpoint.registerStaff;

          if (isPublicEndpoint) {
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
      ),
    );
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
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return dio.delete(path, data: data, queryParameters: queryParameters);
  }
}
