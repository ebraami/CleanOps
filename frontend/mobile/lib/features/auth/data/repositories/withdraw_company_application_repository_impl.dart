import 'package:clean_ops/features/auth/data/datasources/withdraw_company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/domain/repositories/withdraw_company_application_repository.dart';

class WithdrawCompanyApplicationRepositoryImpl
    implements WithdrawCompanyApplicationRepository {
  final WithdrawCompanyApplicationRemoteDataSource remoteDataSource;

  WithdrawCompanyApplicationRepositoryImpl({required this.remoteDataSource});

  @override
  Future<void> withdrawApplication() {
    return remoteDataSource.withdrawApplication();
  }
}
