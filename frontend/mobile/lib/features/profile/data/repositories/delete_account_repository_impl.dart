import 'package:clean_ops/features/profile/data/datasources/delete_account_remote_data_source.dart';
import 'package:clean_ops/features/profile/domain/repositories/delete_account_repository.dart';

class DeleteAccountRepositoryImpl implements DeleteAccountRepository {
  final DeleteAccountRemoteDataSource remoteDataSource;

  DeleteAccountRepositoryImpl({required this.remoteDataSource});

  @override
  Future<void> deleteAccount() {
    return remoteDataSource.deleteAccount();
  }
}
