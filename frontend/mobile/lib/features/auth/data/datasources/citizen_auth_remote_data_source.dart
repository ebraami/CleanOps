import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';

abstract class CitizenAuthRemoteDataSource {
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  );
}

class CitizenAuthRemoteDataSourceImpl
    implements CitizenAuthRemoteDataSource {
  final ApiConsumer apiConsumer;

  CitizenAuthRemoteDataSourceImpl({
    required this.apiConsumer,
  });

  @override
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  ) async {
    final response = await apiConsumer.post(
      ApiEndpoint.registerCitizen,
      data: request.toJson(),
    );

    return CitizenRegisterResponseModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}