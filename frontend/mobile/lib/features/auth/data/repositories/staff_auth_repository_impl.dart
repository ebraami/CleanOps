import 'package:clean_ops/features/auth/data/datasources/staff_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';

class StaffAuthRepositoryImpl implements StaffAuthRepository {
  final StaffAuthRemoteDataSource remoteDataSource;

  StaffAuthRepositoryImpl({required this.remoteDataSource});

  @override
  Future<InviteCodeValidationModel> validateInviteCode(String code) {
    return remoteDataSource.validateInviteCode(code);
  }

  @override
  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  ) {
    return remoteDataSource.registerStaff(request);
  }
}
