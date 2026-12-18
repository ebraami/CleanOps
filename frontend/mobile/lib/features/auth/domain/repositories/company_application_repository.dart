import 'package:clean_ops/features/auth/data/models/company_application_request_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_response_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_status_model.dart';

abstract class CompanyApplicationRepository {
  Future<CompanyApplicationResponseModel> submitApplication(
    CompanyApplicationRequestModel request,
  );

  Future<CompanyApplicationStatusModel> getMyApplication();
}
