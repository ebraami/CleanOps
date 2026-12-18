import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';

abstract class LoginRemoteDataSource {
  Future<CitizenRegisterResponseModel> login(
    LoginRequestModel request,
  );
}

class LoginRemoteDataSourceImpl implements LoginRemoteDataSource {
  final ApiConsumer apiConsumer;

  LoginRemoteDataSourceImpl({
    required this.apiConsumer,
  });

  @override
  Future<CitizenRegisterResponseModel> login(
    LoginRequestModel request,
  ) async {
    final response = await apiConsumer.post(
      ApiEndpoint.login,
      data: request.toJson(),
    );

    return CitizenRegisterResponseModel.fromJson(
      response.data as Map<String, dynamic>,
    );
  }
}