import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:dio/dio.dart';

class AdminApiClient {
  AdminApiClient({Dio? dio, String? baseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl:
                  baseUrl ??
                  const String.fromEnvironment(
                    'CLEANOPS_API_URL',
                    defaultValue: 'https://cleanops-api.fortilabenv.workers.dev',
                  ),
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 20),
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
            ),
          );

  final Dio _dio;
  String? _accessToken;

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  Options _authOptions({bool includeAuth = true}) {
    if (!includeAuth || _accessToken == null || _accessToken!.isEmpty) {
      return Options();
    }
    return Options(headers: {'Authorization': 'Bearer $_accessToken'});
  }

  Future<LoginResponse> login({
    required String email,
    required String password,
  }) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      return LoginResponse.fromJson(_asMap(response.data));
    });
  }

  Future<AdminUser> getMe() async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/api/v1/users/me',
        options: _authOptions(),
      );
      return AdminUser.fromJson(_asMap(response.data));
    });
  }

  Future<AdminUser> updateMe({required String fullName, String? phone}) async {
    return _guard(() async {
      final response = await _dio.patch<dynamic>(
        '/api/v1/users/me',
        data: {
          'fullName': fullName.trim(),
          'phone': (phone ?? '').trim(),
        },
        options: _authOptions(),
      );
      return AdminUser.fromJson(_asMap(response.data));
    });
  }

  Future<PlatformStats> getPlatformStats() async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/api/v1/admin/stats/platform',
        options: _authOptions(),
      );
      return PlatformStats.fromJson(_asMap(response.data));
    });
  }

  Future<List<ApplicationItem>> listApplications({String? status}) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/api/v1/admin/applications',
        queryParameters: status == null || status == 'ALL'
            ? null
            : {'status': status},
        options: _authOptions(),
      );
      final list = response.data is List ? response.data as List : const [];
      return list
          .whereType<Map>()
          .map((e) => ApplicationItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<ApprovalResult> approveApplication(String applicationId) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/admin/applications/$applicationId/approve',
        options: _authOptions(),
      );
      return ApprovalResult.fromJson(_asMap(response.data));
    });
  }

  Future<ApplicationItem> rejectApplication(
    String applicationId, {
    required String rejectionReason,
  }) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/admin/applications/$applicationId/reject',
        data: {'rejectionReason': rejectionReason.trim()},
        options: _authOptions(),
      );
      return ApplicationItem.fromJson(_asMap(response.data));
    });
  }

  Future<List<CompanyItem>> listCompanies({
    bool? active,
    String? search,
  }) async {
    return _guard(() async {
      final query = <String, dynamic>{
        if (active != null) 'active': active,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      };
      final response = await _dio.get<dynamic>(
        '/api/v1/admin/companies',
        queryParameters: query.isEmpty ? null : query,
        options: _authOptions(),
      );
      final list = response.data is List ? response.data as List : const [];
      return list
          .whereType<Map>()
          .map((e) => CompanyItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<List<WasteCategory>> listCategories() async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/api/v1/admin/categories',
        options: _authOptions(),
      );
      final list = response.data is List ? response.data as List : const [];
      return list
          .whereType<Map>()
          .map((e) => WasteCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    });
  }

  Future<WasteCategory> createCategory({
    required String name,
    String? description,
    bool active = true,
  }) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/admin/categories',
        data: {
          'name': name.trim(),
          if (description != null) 'description': description.trim(),
          'active': active,
        },
        options: _authOptions(),
      );
      return WasteCategory.fromJson(_asMap(response.data));
    });
  }

  Future<WasteCategory> updateCategory(
    String categoryId, {
    String? name,
    String? description,
    bool? active,
  }) async {
    return _guard(() async {
      final response = await _dio.patch<dynamic>(
        '/api/v1/admin/categories/$categoryId',
        data: {
          if (name != null) 'name': name.trim(),
          if (description != null) 'description': description.trim(),
          if (active != null) 'active': active,
        },
        options: _authOptions(),
      );
      return WasteCategory.fromJson(_asMap(response.data));
    });
  }

  Future<List<FeedbackTicket>> listFeedbackTickets() async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/api/v1/tickets',
        queryParameters: const {'ticketType': 'GENERAL_APP_FEEDBACK'},
        options: _authOptions(),
      );
      final list = response.data is List ? response.data as List : const [];
      return list
          .whereType<Map>()
          .map((e) => FeedbackTicket.fromJson(Map<String, dynamic>.from(e)))
          .where((t) => t.isGeneralFeedback)
          .toList();
    });
  }

  Future<FeedbackTicket> claimTicket(String ticketId) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/tickets/$ticketId/claim',
        options: _authOptions(),
      );
      return FeedbackTicket.fromJson(_asMap(response.data));
    });
  }

  Future<FeedbackTicket> resolveTicket(
    String ticketId, {
    required String resolutionNote,
  }) async {
    return _guard(() async {
      final response = await _dio.post<dynamic>(
        '/api/v1/tickets/$ticketId/resolve',
        data: {'resolutionNote': resolutionNote.trim()},
        options: _authOptions(),
      );
      return FeedbackTicket.fromJson(_asMap(response.data));
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw _parseError(error);
    }
  }

  static ApiFailure _parseError(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map) {
      final code = data['code']?.toString() ?? 'HTTP_${status ?? 'ERROR'}';
      final detail =
          data['detail']?.toString() ??
          data['title']?.toString() ??
          error.message ??
          'Request failed.';
      return ApiFailure(code: code, message: detail, statusCode: status);
    }
    if (error.type == DioExceptionType.connectionError) {
      return const ApiFailure(
        code: 'NETWORK_ERROR',
        message:
            'Could not reach the CleanOps API. Check your connection or backend CORS configuration.',
      );
    }
    return ApiFailure(
      code: status == null ? 'NETWORK_ERROR' : 'HTTP_$status',
      message: error.message ?? 'Unexpected error occurred.',
      statusCode: status,
    );
  }

  static Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }
}
