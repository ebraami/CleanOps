import 'package:clean_ops/features/auth/data/datasources/company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/models/company_application_request_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_response_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_status_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';

class CompanyApplicationRepositoryImpl implements CompanyApplicationRepository {
  final CompanyApplicationRemoteDataSource remoteDataSource;

  CompanyApplicationRepositoryImpl({required this.remoteDataSource});

  @override
  Future<CompanyApplicationResponseModel> submitApplication(
    CompanyApplicationRequestModel request,
  ) {
    return remoteDataSource.submitApplication(request);
  }

  @override
  Future<CompanyApplicationStatusModel> getMyApplication() {
    return remoteDataSource.getMyApplication();
  }
}
