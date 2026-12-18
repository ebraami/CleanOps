import 'package:clean_ops/features/auth/data/datasources/login_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';

class LoginRepositoryImpl implements LoginRepository {
  final LoginRemoteDataSource remoteDataSource;

  LoginRepositoryImpl({required this.remoteDataSource});

  @override
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request) {
    return remoteDataSource.login(request);
  }

  @override
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken) {
    return remoteDataSource.loginWithGoogle(idToken);
  }
}
