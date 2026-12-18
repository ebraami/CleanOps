import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';

abstract class DeleteAccountRemoteDataSource {
  Future<void> deleteAccount();
}

class DeleteAccountRemoteDataSourceImpl
    implements DeleteAccountRemoteDataSource {
  final ApiConsumer apiConsumer;

  DeleteAccountRemoteDataSourceImpl({required this.apiConsumer});

  @override
  Future<void> deleteAccount() async {
    await apiConsumer.delete(ApiEndpoint.deleteCurrentUser);
  }
}
