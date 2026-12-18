import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';

abstract class WithdrawCompanyApplicationRemoteDataSource {
  Future<void> withdrawApplication();
}

class WithdrawCompanyApplicationRemoteDataSourceImpl
    implements WithdrawCompanyApplicationRemoteDataSource {
  final ApiConsumer apiConsumer;

  WithdrawCompanyApplicationRemoteDataSourceImpl({required this.apiConsumer});

  @override
  Future<void> withdrawApplication() async {
    await apiConsumer.post(ApiEndpoint.withdrawCompanyApplication);
  }
}
