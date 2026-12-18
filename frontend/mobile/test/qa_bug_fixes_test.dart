import 'dart:async';

import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/errors/auth_notice_type.dart';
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
import 'package:clean_ops/features/auth/presentation/view/pending_company_view.dart';
import 'package:clean_ops/features/auth/presentation/view/role_selection_screen.dart';
import 'package:clean_ops/features/auth/presentation/view/staff_signup_view.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_back_button.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/auth_terms_agreement.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/login_view_body.dart';
import 'package:clean_ops/features/onboarding/presentation/view/onboarding_view.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_primary_action_button.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_step_indicator.dart';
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
import 'package:google_sign_in/google_sign_in.dart';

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
      expect(
        find.text(
          'Google Sign-In did not complete. Please select a Google account or try again.',
        ),
        findsOneWidget,
      );
      await loginCubit.close();
      await formCubit.close();
    },
  );

  test(
    'GoogleSignInIdentityService surfaces Android CredentialManager config errors disguised as cancel',
    () {
      final configCancel = GoogleSignInIdentityService.exceptionForGoogleSignIn(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: '[28444] Developer console is not set up correctly.',
        ),
      );
      expect(configCancel, isNotNull);
      expect(configCancel!.message, contains('28444'));

      final realCancel = GoogleSignInIdentityService.exceptionForGoogleSignIn(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.canceled,
          description: 'User canceled the sign-in flow',
        ),
      );
      expect(realCancel, isNull);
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

      final router = GoRouter(
        initialLocation: AppRouter.kCitizenProfileView,
        routes: [
          GoRoute(
            path: AppRouter.kCitizenProfileView,
            builder: (_, _) => const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: ProfileReadonlyCard(user: user),
              ),
              bottomNavigationBar: ProfileBottomNavigationBar(),
            ),
          ),
          GoRoute(
            path: '/citizen/reports',
            builder: (_, _) => const Scaffold(body: Text('REPORTS_ROUTE')),
          ),
        ],
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.5),
          ),
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('REPORTS_ROUTE'), findsOneWidget);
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

  testWidgets(
    'Onboarding keeps Skip, dots, and Next button static while sliding page content',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: OnboardingView()));
      await tester.pumpAndSettle();

      final skipBefore = tester.getRect(find.text('Skip'));
      final nextBefore = tester.getRect(find.byType(CustomOnboardingButton));
      final dotsBefore = tester.getRect(
        find.byType(CustomOnboardingPageIndicator),
      );
      final titleBefore = tester.getRect(find.text('Welcome to\nCleanOps!'));

      final gesture = await tester.startGesture(const Offset(320, 560));
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-140, 0));
      await tester.pump();

      expect(tester.getRect(find.text('Skip')), skipBefore);
      expect(
        tester.getRect(find.byType(CustomOnboardingButton)),
        nextBefore,
      );
      expect(
        tester.getRect(find.byType(CustomOnboardingPageIndicator)),
        dotsBefore,
      );
      expect(
        tester.getRect(find.text('Welcome to\nCleanOps!')).left,
        lessThan(titleBefore.left),
      );

      await gesture.moveBy(const Offset(-150, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Snap a Photo\nof the Problem'), findsOneWidget);
      expect(tester.getRect(find.text('Skip')), skipBefore);
      expect(
        tester.getRect(find.byType(CustomOnboardingButton)),
        nextBefore,
      );
    },
  );

  testWidgets(
    'Citizen Google sign-in navigates from LoginViewBody to citizen profile route',
    (tester) async {
      final googleService = _TokenGoogleService('valid-google-id-token');
      final loginCubit = AuthLoginCubit(
        repository: _GoogleCitizenLoginRepo(),
        tokenStorage: _MemTokenStorage(),
        googleIdentityService: googleService,
      );
      final formCubit = LoginFormCubit();
      String? navigatedExtraEmail;

      final router = GoRouter(
        initialLocation: AppRouter.kLoginView,
        routes: [
          GoRoute(
            path: AppRouter.kLoginView,
            builder: (_, _) => MultiBlocProvider(
              providers: [
                BlocProvider.value(value: loginCubit),
                BlocProvider.value(value: formCubit),
              ],
              child: const LoginViewBody(),
            ),
          ),
          GoRoute(
            path: AppRouter.kCitizenProfileView,
            builder: (_, state) {
              navigatedExtraEmail = (state.extra as ProfileDisplayData?)?.email;
              return const Scaffold(body: Text('CITIZEN_PROFILE_ROUTE'));
            },
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continue with Google'));
      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('CITIZEN_PROFILE_ROUTE'), findsOneWidget);
      expect(navigatedExtraEmail, 'citizen.google@cleanops.test');

      await loginCubit.close();
      await formCubit.close();
    },
  );

  test(
    'AuthLoginCubit maps APPLICATION_WITHDRAWN to Application Withdrawn warning notice',
    () async {
      final req = RequestOptions(path: '/api/v1/auth/login');
      final repo = _WithdrawnLoginRepo(
        DioException(
          requestOptions: req,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: req,
            statusCode: 403,
            data: {
              'code': 'APPLICATION_WITHDRAWN',
              'status': 403,
              'detail': 'Your company application was withdrawn.',
            },
          ),
        ),
      );

      final cubit = AuthLoginCubit(
        repository: repo,
        tokenStorage: _MemTokenStorage(),
        googleIdentityService: _HungGoogleService(),
      );

      await cubit.login(
        email: 'manager@cleanops.test',
        password: 'Password123!',
      );

      expect(cubit.state.banner?.title, 'Application Withdrawn');
      expect(cubit.state.banner?.message, 'You withdrew your company application.');
      expect(cubit.state.banner?.type, AuthNoticeType.warning);
      await cubit.close();
    },
  );

  testWidgets('PendingCompanyView displays Application Withdrawn state clearly', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PendingCompanyView(
          initialData: PendingCompanyDisplayData(
            companyName: 'Withdrawn Co',
            regionName: 'Cairo',
            submittedAt: '18 Dec 2026',
            status: 'WITHDRAWN',
          ),
        ),
      ),
    );

    expect(find.text('Application Withdrawn'), findsOneWidget);
    expect(find.text('WITHDRAWN'), findsOneWidget);
    expect(find.text('Application Rejected'), findsNothing);
    expect(find.text('Withdraw Application'), findsNothing);
  });
}

class _TokenGoogleService implements GoogleIdentityService {
  _TokenGoogleService(this.token);
  final String token;

  @override
  Future<String?> authenticateAndGetIdToken() async => token;

  @override
  Future<void> signOut() async {}
}

class _GoogleCitizenLoginRepo implements LoginRepository {
  @override
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request) =>
      throw UnimplementedError();

  @override
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken) async {
    return const CitizenRegisterResponseModel(
      accessToken: 'jwt-google-123',
      tokenType: 'Bearer',
      expiresInSeconds: 3600,
      user: CitizenUserModel(
        id: 'u-google-1',
        fullName: 'Citizen Google',
        email: 'citizen.google@cleanops.test',
        authProvider: 'GOOGLE',
        role: 'CITIZEN',
        accountStatus: 'ACTIVE',
      ),
    );
  }
}

class _WithdrawnLoginRepo implements LoginRepository {
  _WithdrawnLoginRepo(this.error);
  final DioException error;

  @override
  Future<CitizenRegisterResponseModel> login(LoginRequestModel request) async =>
      throw error;

  @override
  Future<CitizenRegisterResponseModel> loginWithGoogle(String idToken) =>
      throw UnimplementedError();
}
