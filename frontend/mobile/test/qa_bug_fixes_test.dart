import 'dart:async';

import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/storage/token_storage.dart';
import 'package:clean_ops/core/widgets/clean_ops_input_prefix_icon.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_state.dart';
import 'package:clean_ops/features/auth/company_application/presentation/view/company_application_view.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_request_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_response_model.dart';
import 'package:clean_ops/features/auth/data/models/company_application_status_model.dart';
import 'package:clean_ops/features/auth/data/models/invite_code_validation_model.dart';
import 'package:clean_ops/features/auth/data/models/login_request_model.dart';
import 'package:clean_ops/features/auth/data/models/staff_register_request_model.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';
import 'package:clean_ops/features/auth/presentation/view/login_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_terms_agreement.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_view_body.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_bottom_navigation_bar.dart';
import 'package:clean_ops/features/profile/presentation/view/widgets/profile_readonly_card.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class _MemTokenStorage implements TokenStorage {
  String? _token;
  @override
  Future<void> deleteAccessToken() async => _token = null;
  @override
  Future<String?> getAccessToken() async => _token;
  @override
  Future<void> saveAccessToken(String token) async => _token = token;
}

class _HungGoogleService implements GoogleIdentityService {
  final Completer<String?> completer = Completer<String?>();
  @override
  Future<String?> authenticateAndGetIdToken() => completer.future;
  @override
  Future<void> signOut() async {}
}

class _StubLoginRepo implements LoginRepository {
  @override
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request) =>
      throw UnimplementedError();
  @override
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken) =>
      throw UnimplementedError();
}

class _FailStaffRepo implements StaffAuthRepository {
  _FailStaffRepo(this.error);
  final DioException error;

  @override
  Future<InviteCodeValidationModel> validateInviteCode(String code) async =>
      throw error;

  @override
  Future<CitizenRegisterResponseModel> registerStaff(
    StaffRegisterRequestModel request,
  ) => throw UnimplementedError();
}

class _FailCompanyRepo implements CompanyApplicationRepository {
  _FailCompanyRepo(this.error);
  final DioException error;

  @override
  Future<CompanyApplicationStatusModel> getMyApplication() =>
      throw UnimplementedError();

  @override
  Future<CompanyApplicationResponseModel> submitApplication(
    CompanyApplicationRequestModel request,
  ) async => throw error;
}

Widget _localizedApp(Widget child) => MaterialApp(home: child);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    configureDependencies();
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets(
    'CleanOpsInputPrefixIcon normalizes bare SVG asset names and loads full paths',
    (tester) async {
      await tester.pumpWidget(
        _localizedApp(
          const Scaffold(
            body: Column(
              children: [
                CleanOpsInputPrefixIcon(iconAsset: 'icon_mail.svg'),
                CleanOpsInputPrefixIcon(
                  iconAsset: 'assets/images/figma/icon_lock.svg',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final svgs = tester.widgetList<SvgPicture>(find.byType(SvgPicture));
      expect(svgs, hasLength(2));
      for (final svg in svgs) {
        final loader = svg.bytesLoader as SvgAssetLoader;
        expect(loader.assetName, startsWith('assets/images/figma/'));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('LoginView does not throw asset errors for prefix SVG icons', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedApp(const LoginView()));
    await tester.pumpAndSettle();

    final svgs = tester.widgetList<SvgPicture>(find.byType(SvgPicture)).toList();
    expect(svgs.length, greaterThanOrEqualTo(4));
    for (final svg in svgs) {
      final loader = svg.bytesLoader as SvgAssetLoader;
      expect(loader.assetName, startsWith('assets/images/figma/'));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Google Sign-In shows loading on Google button without showing Logging in on email button',
    (tester) async {
      final googleService = _HungGoogleService();
      final loginCubit = AuthLoginCubit(
        repository: _StubLoginRepo(),
        tokenStorage: _MemTokenStorage(),
        googleIdentityService: googleService,
      );
      final formCubit = LoginFormCubit();

      await tester.pumpWidget(
        _localizedApp(
          MultiBlocProvider(
            providers: [
              BlocProvider.value(value: loginCubit),
              BlocProvider.value(value: formCubit),
            ],
            child: const LoginViewBody(),
          ),
        ),
      );

      await tester.tap(find.text('Continue with Google'));
      await tester.pump();

      expect(find.text('Connecting...'), findsOneWidget);
      expect(find.text('Logging in...'), findsNothing);
      expect(find.text('Log In'), findsOneWidget);

      googleService.completer.complete(null);
      await tester.pumpAndSettle();
      await loginCubit.close();
      await formCubit.close();
    },
  );

  testWidgets(
    'StaffSignupView maps 404 INVALID_INVITE_CODE to invalid message instead of unavailable',
    (tester) async {
      final req = RequestOptions(path: AppRouter.kStaffSignupView);
      final dioErr = DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: req,
          statusCode: 404,
          data: {
            'code': 'INVALID_INVITE_CODE',
            'status': 404,
            'detail': 'Invite code is invalid or the company is not approved',
          },
        ),
      );

      final cubit = StaffAuthCubit(
        repository: _FailStaffRepo(dioErr),
        tokenStorage: _MemTokenStorage(),
      );

      await tester.pumpWidget(
        _localizedApp(
          BlocProvider.value(value: cubit, child: const StaffSignupView()),
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'BADCODE1');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(
        find.text('Invite code is invalid or the company is not approved'),
        findsOneWidget,
      );
      expect(
        find.text('Invite validation is currently unavailable'),
        findsNothing,
      );

      await cubit.close();
    },
  );

  testWidgets(
    'AuthRoleSelectionView, StaffSignupView, and CompanyApplicationView back buttons safely fall back when stack cannot pop',
    (tester) async {
      final router = GoRouter(
        initialLocation: AppRouter.kRegisterRoleView,
        routes: [
          GoRoute(
            path: AppRouter.kLoginView,
            builder: (_, _) => const Scaffold(body: Text('LOGIN_ROUTE')),
          ),
          GoRoute(
            path: AppRouter.kRegisterRoleView,
            builder: (_, _) => const AuthRoleSelectionView(),
          ),
          GoRoute(
            path: AppRouter.kStaffSignupView,
            builder: (_, _) => BlocProvider(
              create: (_) => getIt<StaffAuthCubit>(),
              child: const StaffSignupView(),
            ),
          ),
          GoRoute(
            path: AppRouter.kCompanyApplicationView,
            builder: (_, _) => const CompanyApplicationView(),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      // From Role Selection with empty stack -> safely routes to Login
      await tester.tap(find.byType(AuthBackButton));
      await tester.pumpAndSettle();
      expect(find.text('LOGIN_ROUTE'), findsOneWidget);

      // From Staff Signup with empty stack -> safely routes to Role Selection
      router.go(AppRouter.kStaffSignupView);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AuthBackButton));
      await tester.pumpAndSettle();
      expect(find.text('Choose your role'), findsOneWidget);

      // From Company Application with empty stack -> safely routes to Role Selection
      router.go(AppRouter.kCompanyApplicationView);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(IconButton).first);
      await tester.pumpAndSettle();
      expect(find.text('Choose your role'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Profile bottom navigation bar handles large text scale and interactive tabs without overflow',
    (tester) async {
      const user = ProfileDisplayData(
        fullName: 'Ebraam Test',
        email: 'ebraam.long.email@cleanops.test',
        role: 'CITIZEN',
        accountStatus: 'ACTIVE',
        authProvider: 'LOCAL',
        phone: '+201000000099',
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.5),
          ),
          child: _localizedApp(
            const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: ProfileReadonlyCard(user: user),
              ),
              bottomNavigationBar: ProfileBottomNavigationBar(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reports'));
      await tester.pump();
      expect(find.text('Reports is coming soon.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Ensure CitizenProfileView also renders cleanly with full asset paths
      await tester.pumpWidget(_localizedApp(const CitizenProfileView(user: user)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AuthTermsAgreement opens Terms of Service dialog on link tap', (
    tester,
  ) async {
    await tester.pumpWidget(
      _localizedApp(
        Scaffold(
          body: AuthTermsAgreement(value: false, onChanged: (_) {}),
        ),
      ),
    );

    await tester.tap(find.text('Terms of Service'));
    await tester.pumpAndSettle();

    expect(find.text('Terms of Service'), findsNWidgets(2));
    expect(find.text('Close'), findsOneWidget);
  });

  test('CompanyApplicationCubit uses ProblemDetailParser for VALIDATION_ERROR', () async {
    final req = RequestOptions(path: '/api/v1/auth/register/company-application');
    final err = DioException(
      requestOptions: req,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: req,
        statusCode: 400,
        data: {
          'code': 'VALIDATION_ERROR',
          'detail': 'Invalid input',
          'fieldErrors': {'companyName': 'must not be blank'},
        },
      ),
    );

    final cubit = CompanyApplicationCubit(
      repository: _FailCompanyRepo(err),
      tokenStorage: _MemTokenStorage(),
    );
    cubit.updateFullName('Manager One');
    cubit.updateEmail('mgr@cleanops.test');
    cubit.updatePassword('CleanOps123!');
    cubit.updateConfirmPassword('CleanOps123!');
    cubit.updateCompanyName('Clean Co');
    cubit.updateRegionName('Cairo');
    cubit.updateCompanyEmail('co@cleanops.test');

    await cubit.submitApplication();
    expect(cubit.state.status, CompanyApplicationStatus.failure);
    expect(cubit.state.errorMessage, contains('companyName: must not be blank'));

    await cubit.close();
  });
}
