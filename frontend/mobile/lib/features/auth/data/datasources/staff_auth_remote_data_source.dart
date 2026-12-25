import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';

abstract class StaffAuthRemoteDataSource {
  Future<InviteCodeValidationModel> validateInviteCode(String code);

  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  );
}

class StaffAuthRemoteDataSourceImpl implements StaffAuthRemoteDataSource {
  final ApiConsumer apiConsumer;

  StaffAuthRemoteDataSourceImpl({required this.apiConsumer});

  @override
  Future<InviteCodeValidationModel> validateInviteCode(String code) async {
    final response = await apiConsumer.get(
      ApiEndpoint.validateInviteCode,
      queryParameters: {'code': code},
    );

    return InviteCodeValidationModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  ) async {
    final response = await apiConsumer.post(
      ApiEndpoint.registerStaff,
      data: request.toJson(),
    );

    return CitizenRegisterResponseModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
