import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';

abstract class UserRepository {
  Future<CitizenUserModel> getMe();
  Future<CitizenUserModel> updateMe({
    required String fullName,
    String? phone,
  });
}
