import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/profile/data/datasources/user_remote_data_source.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  final UserRemoteDataSource remoteDataSource;

  UserRepositoryImpl({required this.remoteDataSource});

  @override
  Future<CitizenUserModel> getMe() {
    return remoteDataSource.getMe();
  }

  @override
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  }) {
    return remoteDataSource.updateMe(
      fullName: fullName,
      phone: phone,
    );
  }
}
