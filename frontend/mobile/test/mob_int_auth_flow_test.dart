import 'package:clean_ops/core/errors/problem_detail_parser.dart';
import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/routing/auth_session_navigator.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/features/auth/data/datasources/company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';
import 'package:clean_ops/features/auth/data/repositories/company_application_repository_impl.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_state.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_state.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_state.dart';
import 'package:clean_ops/features/profile/data/datasources/user_remote_data_source.dart';
import 'package:clean_ops/features/profile/data/repositories/user_repository_impl.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

CitizenUserModel _buildUser({
  String id = 'user-1',
  String fullName = 'Ebraam Ehab',
  String email = 'ebraam@example.com',
  String? phone = '+201000000001',
  String authProvider = 'LOCAL',
  String role = 'CITIZEN',
  String accountStatus = 'ACTIVE',
}) {
  return CitizenUserModel(
    id: id,
    fullName: fullName,
    email: email,
    phone: phone,
    authProvider: authProvider,
    role: role,
    accountStatus: accountStatus,
  );
}

CitizenRegisterResponseModel _buildAuthResponse({
  String accessToken = 'jwt-token-123',
  CitizenUserModel? user,
}) {
  return CitizenRegisterResponseModel(
    accessToken: accessToken,
    tokenType: 'Bearer',
    expiresInSeconds: 3600,
    user: user ?? _buildUser(),
  );
}

class _FakeTokenStorage implements TokenStorage {
  String? token;
  int deleteCount = 0;

  @override
  Future<void> saveAccessToken(String token) async {
    this.token = token;
  }

  @override
  Future<String?> getAccessToken() async => token;

  @override
  Future<void> deleteAccessToken() async {
    token = null;
    deleteCount++;
  }
}

class _FakeGoogleIdentityService implements GoogleIdentityService {
  String? nextIdToken;
  Exception? errorToThrow;
  int signOutCount = 0;

  @override
  Future<String?> authenticateAndGetIdToken() async {
    if (errorToThrow != null) throw errorToThrow!;
    return nextIdToken;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
  }
}

class _FakeLoginRepository implements LoginRepository {
  Future<CitizenRegisterResponseModel> Function(LoginRequestModel request)?
  onLogin;
  Future<CitizenRegisterResponseModel> Function(String idToken)?
  onLoginWithGoogle;

  @override
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request) {
    return onLogin!(request);
  }

  @override
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken) {
    return onLoginWithGoogle!(idToken);
  }
}

class _FakeCitizenAuthRepository implements CitizenAuthRepository {
  @override
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  ) async {
    return _buildAuthResponse(
      accessToken: 'citizen-signup-jwt',
      user: _buildUser(
        fullName: request.fullName,
        email: request.email,
        phone: request.phone,
      ),
    );
  }
}

class _FakeStaffAuthRepository implements StaffAuthRepository {
  Future<CitizenRegisterResponseModel> Function(
    StaffRegisterRequestModel request,
  )?
  onRegisterStaff;

  @override
  Future<InviteCodeValidationModel> validateInviteCode(String code) {
    throw UnimplementedError();
  }

  @override
  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  ) {
    return onRegisterStaff!(request);
  }
}

class _FakeApiConsumer implements ApiConsumer {
  String? lastMethod;
  String? lastPath;
  Object? lastData;
  Response Function(String method, String path, Object? data)? responder;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    lastMethod = 'GET';
    lastPath = path;
    lastData = queryParameters;
    return responder!('GET', path, null);
  }

  @override
  Future<Response> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    lastMethod = 'POST';
    lastPath = path;
    lastData = data;
    return responder!('POST', path, data);
  }

  @override
  Future<Response> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    lastMethod = 'PUT';
    lastPath = path;
    lastData = data;
    return responder!('PUT', path, data);
  }

  @override
  Future<Response> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    lastMethod = 'PATCH';
    lastPath = path;
    lastData = data;
    return responder!('PATCH', path, data);
  }

  @override
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    lastMethod = 'DELETE';
    lastPath = path;
    lastData = data;
    return responder!('DELETE', path, data);
  }
}

DioException _problemException({
  required int statusCode,
  required Map<String, dynamic> body,
}) {
  final requestOptions = RequestOptions(path: '/test');
  return DioException(
    requestOptions: requestOptions,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: requestOptions,
      statusCode: statusCode,
      data: body,
    ),
  );
}

void main() {
  group('ProblemDetailParser', () {
    test('parses Map and fieldErrors list ProblemDetail payloads', () {
      final err = _problemException(
        statusCode: 400,
        body: {
          'code': 'VALIDATION_ERROR',
          'detail': 'One or more fields failed validation',
          'errors': [
            {'field': 'email', 'message': 'Invalid email'},
          ],
        },
      );

      final parsed = ProblemDetailParser.parse(err);

      expect(parsed, isNotNull);
      expect(parsed!.statusCode, 400);
      expect(parsed.code, 'VALIDATION_ERROR');
      expect(parsed.detail, 'One or more fields failed validation');
      expect(parsed.fieldErrors['email'], 'Invalid email');
    });
  });

  group('AuthSessionNavigator', () {
    test(
      'resolves routes across citizen, pending staff/company, and active roles',
      () {
        final citizen = AuthSessionNavigator.resolve(_buildUser());
        expect(citizen.route, AppRouter.kCitizenHomeView);
        expect(citizen.extra, isA<ProfileDisplayData>());

        final pendingCompany = AuthSessionNavigator.resolve(
          _buildUser(
            role: 'COMPANY_MANAGER',
            accountStatus: 'PENDING_APPROVAL',
          ),
        );
        expect(pendingCompany.route, AppRouter.kPendingCompanyView);

        final pendingOps = AuthSessionNavigator.resolve(
          _buildUser(
            role: 'OPERATIONS_MANAGER',
            accountStatus: 'PENDING_APPROVAL',
          ),
        );
        expect(pendingOps.route, AppRouter.kPendingStaffView);

        final pendingMember = AuthSessionNavigator.resolve(
          _buildUser(role: 'TEAM_MEMBER', accountStatus: 'PENDING_APPROVAL'),
        );
        expect(pendingMember.route, AppRouter.kPendingStaffView);

        final activeCompany = AuthSessionNavigator.resolve(
          _buildUser(role: 'COMPANY_MANAGER', accountStatus: 'ACTIVE'),
        );
        expect(activeCompany.route, AppRouter.kCompanyDashboardView);
        final activeOperationsManager = AuthSessionNavigator.resolve(
          _buildUser(role: 'OPERATIONS_MANAGER', accountStatus: 'ACTIVE'),
        );
        expect(activeOperationsManager.route, AppRouter.kOpsDashboardView);
        expect(activeOperationsManager.extra, isA<CitizenUserModel>());
        final activeTeamMemberUser = _buildUser(
          id: 'unmapped-team-member',
          role: 'TEAM_MEMBER',
          accountStatus: 'ACTIVE',
        );
        final activeTeamMember = AuthSessionNavigator.resolve(
          activeTeamMemberUser,
        );
        expect(activeTeamMember.route, AppRouter.kCrewTasksView);
        expect(activeTeamMember.extra, isA<CitizenUserModel>());
        expect(activeTeamMember.kind, AuthDestinationKind.activeStaffProfile);

        final admin = AuthSessionNavigator.resolve(
          _buildUser(role: 'PLATFORM_ADMIN', accountStatus: 'ACTIVE'),
        );
        expect(admin.isAllowed, isFalse);
        expect(admin.kind, AuthDestinationKind.webOnlyRole);
      },
    );
  });

  group('AuthLoginCubit & CitizenSignupCubit Google + token flows', () {
    test(
      'loginWithGoogle saves token on success and handles cancellation',
      () async {
        final storage = _FakeTokenStorage();
        final googleService = _FakeGoogleIdentityService()
          ..nextIdToken = 'google-id-token-01234567890123456789';
        final loginRepo = _FakeLoginRepository()
          ..onLoginWithGoogle = (idToken) async => _buildAuthResponse(
            accessToken: 'google-jwt',
            user: _buildUser(authProvider: 'GOOGLE'),
          );

        final cubit = AuthLoginCubit(
          repository: loginRepo,
          tokenStorage: storage,
          googleIdentityService: googleService,
        );

        await cubit.loginWithGoogle();
        expect(cubit.state.status, AuthLoginStatus.success);
        expect(storage.token, 'google-jwt');
        expect(cubit.state.loginResponse?.user.authProvider, 'GOOGLE');

        googleService.nextIdToken = null;
        await cubit.loginWithGoogle();
        expect(cubit.state.status, AuthLoginStatus.initial);
        expect(cubit.state.banner, isNull);

        await cubit.close();
      },
    );

    test('login rejects PLATFORM_ADMIN without retaining JWT', () async {
      final storage = _FakeTokenStorage();
      final loginRepo = _FakeLoginRepository()
        ..onLogin = (_) async => _buildAuthResponse(
          user: _buildUser(role: 'PLATFORM_ADMIN', accountStatus: 'ACTIVE'),
        );

      final cubit = AuthLoginCubit(
        repository: loginRepo,
        tokenStorage: storage,
        googleIdentityService: _FakeGoogleIdentityService(),
      );

      await cubit.login(email: 'admin@cleanops.io', password: 'Password123!');

      expect(cubit.state.status, AuthLoginStatus.failure);
      expect(storage.token, isNull);
      expect(storage.deleteCount, 1);

      await cubit.close();
    });

    test(
      'CitizenSignupCubit persists JWT on email signup and Google signup',
      () async {
        final storage = _FakeTokenStorage();
        final googleService = _FakeGoogleIdentityService()
          ..nextIdToken = 'google-id-token-01234567890123456789';
        final loginRepo = _FakeLoginRepository()
          ..onLoginWithGoogle = (idToken) async => _buildAuthResponse(
            accessToken: 'google-signup-jwt',
            user: _buildUser(authProvider: 'GOOGLE'),
          );

        final cubit = CitizenSignupCubit(
          repository: _FakeCitizenAuthRepository(),
          tokenStorage: storage,
          loginRepository: loginRepo,
          googleIdentityService: googleService,
        );

        await cubit.registerCitizen(
          fullName: 'Ebraam Ehab',
          email: 'ebraam@example.com',
          password: 'Password123!',
        );
        expect(cubit.state.status, CitizenSignupStatus.success);
        expect(storage.token, 'citizen-signup-jwt');

        await cubit.signUpWithGoogle();
        expect(cubit.state.status, CitizenSignupStatus.success);
        expect(storage.token, 'google-signup-jwt');

        await cubit.close();
      },
    );
  });

  group('StaffAuthCubit capacity error code', () {
    test('captures CAPACITY_EXCEEDED error code from 409 response', () async {
      final storage = _FakeTokenStorage();
      final staffRepo = _FakeStaffAuthRepository()
        ..onRegisterStaff = (_) async {
          throw _problemException(
            statusCode: 409,
            body: {
              'code': 'CAPACITY_EXCEEDED',
              'detail': 'Operations manager limit reached',
            },
          );
        };

      final cubit = StaffAuthCubit(
        repository: staffRepo,
        tokenStorage: storage,
      );

      await cubit.registerStaff(
        const StaffRegisterRequestModel(
          inviteCode: 'INV-1234',
          targetRole: 'OPERATIONS_MANAGER',
          fullName: 'Staff User',
          email: 'staff@example.com',
          password: 'Password123!',
        ),
      );

      expect(cubit.state.registerStatus, StaffAuthStatus.failure);
      expect(cubit.state.registerErrorCode, 'CAPACITY_EXCEEDED');
      expect(
        cubit.state.registerErrorMessage,
        'Operations manager limit reached',
      );

      await cubit.close();
    });
  });

  group('UserRepository & CompanyApplicationRepository endpoints', () {
    test('UserRepository calls GET and PATCH /api/v1/users/me', () async {
      final api = _FakeApiConsumer()
        ..responder = (method, path, data) => Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 200,
          data: {
            'id': 'u-1',
            'fullName': method == 'PATCH' ? 'Updated Name' : 'Original Name',
            'email': 'citizen@cleanops.test',
            'phone': method == 'PATCH' ? '+201111111111' : null,
            'authProvider': 'LOCAL',
            'role': 'CITIZEN',
            'accountStatus': 'ACTIVE',
          },
        );

      final repo = UserRepositoryImpl(
        remoteDataSource: UserRemoteDataSourceImpl(apiConsumer: api),
      );

      final me = await repo.getMe();
      expect(api.lastMethod, 'GET');
      expect(api.lastPath, '/api/v1/users/me');
      expect(me.fullName, 'Original Name');

      final updated = await repo.updateMe(
        fullName: ' Updated Name ',
        phone: ' +201111111111 ',
      );
      expect(api.lastMethod, 'PATCH');
      expect(api.lastPath, '/api/v1/users/me');
      expect(api.lastData, {
        'fullName': 'Updated Name',
        'phone': '+201111111111',
      });
      expect(updated.fullName, 'Updated Name');
    });

    test(
      'CompanyApplicationRepository fetches GET /api/v1/applications/me',
      () async {
        final api = _FakeApiConsumer()
          ..responder = (method, path, data) => Response(
            requestOptions: RequestOptions(path: path),
            statusCode: 200,
            data: {
              'id': 'app-1',
              'status': 'REJECTED',
              'companyName': 'GreenCo',
              'regionName': 'Cairo',
              'submittedAt': '2026-12-18T10:00:00Z',
              'reviewedAt': '2026-12-18T11:00:00Z',
              'rejectionReason': 'Missing license',
            },
          );

        final repo = CompanyApplicationRepositoryImpl(
          remoteDataSource: CompanyApplicationRemoteDataSourceImpl(
            apiConsumer: api,
          ),
        );

        final app = await repo.getMyApplication();
        expect(api.lastMethod, 'GET');
        expect(api.lastPath, '/api/v1/applications/me');
        expect(app.status, 'REJECTED');
        expect(app.companyName, 'GreenCo');
        expect(app.rejectionReason, 'Missing license');
      },
    );
  });
}
