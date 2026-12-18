import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/company_application_request_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_response_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_status_model.dart';

abstract class CompanyApplicationRemoteDataSource {
  Future<CompanyApplicationResponseModel> submitApplication(
    CompanyApplicationRequestModel request,
  );

  Future<CompanyApplicationStatusModel> getMyApplication();
}

class CompanyApplicationRemoteDataSourceImpl
    implements CompanyApplicationRemoteDataSource {
  final ApiConsumer apiConsumer;

  CompanyApplicationRemoteDataSourceImpl({required this.apiConsumer});

  @override
  Future<CompanyApplicationResponseModel> submitApplication(
    CompanyApplicationRequestModel request,
  ) async {
    final response = await apiConsumer.post(
      ApiEndpoint.registerCompanyApplication,
      data: request.toJson(),
    );

    return CompanyApplicationResponseModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<CompanyApplicationStatusModel> getMyApplication() async {
    final response = await apiConsumer.get(ApiEndpoint.myApplication);

    return CompanyApplicationStatusModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
