import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';

abstract class StaffAuthRepository {
  Future<InviteCodeValidationModel> validateInviteCode(String code);

  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  );
}
