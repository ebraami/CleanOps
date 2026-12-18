import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';

abstract class UserRemoteDataSource {
  Future<CitizenUserModel> getMe();
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  });
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  final ApiConsumer apiConsumer;

  UserRemoteDataSourceImpl({required this.apiConsumer});

  @override
  Future<CitizenUserModel> getMe() async {
    final response = await apiConsumer.get(ApiEndpoint.currentUser);
    return CitizenUserModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  @override
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  }) async {
    final response = await apiConsumer.patch(
      ApiEndpoint.currentUser,
      data: {
        'fullName': fullName.trim(),
        'phone': phone?.trim() ?? '',
      },
    );

    return CitizenUserModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
