import 'package:clean_ops/features/auth/data/datasources/citizen_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';

class CitizenAuthRepositoryImpl implements CitizenAuthRepository {
  final CitizenAuthRemoteDataSource remoteDataSource;

  CitizenAuthRepositoryImpl({
    required this.remoteDataSource,
  });

  @override
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  ) {
    return remoteDataSource.registerCitizen(request);
  }
}