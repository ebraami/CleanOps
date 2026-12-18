import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';

abstract class LoginRepository {
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request);
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken);
}
