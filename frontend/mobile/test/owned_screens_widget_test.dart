import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_request_model.dart';
import 'package:clean_ops/features/auth/data/models/citizen_register_response_model.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';
import 'package:clean_ops/features/auth/presentation/view/login_view.dart';
import 'package:clean_ops/features/auth/presentation/view/widgets/citizen_signup_view_body.dart';
import 'package:clean_ops/features/onboarding/presentation/view/onboarding_view.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';
import 'package:clean_ops/features/profile/presentation/view/citizen_profile_view.dart';
import 'package:clean_ops/features/splash/presentation/view/splash_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class FakeCitizenAuthRepository implements CitizenAuthRepository {
  String? submittedPassword;

  @override
  Future<CitizenRegisterResponseModel> registerCitizen(
    CitizenRegisterRequestModel request,
  ) async {
    submittedPassword = request.password;
    throw Exception('Test completed');
  }
}

void _useReferencePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

ProfileDisplayData _profile({
  String fullName = 'Mariyam Ayman',
  String email = 'mariyam@example.com',
}) => ProfileDisplayData(
  fullName: fullName,
  email: email,
  role: 'CITIZEN',
  accountStatus: 'ACTIVE',
  authProvider: 'LOCAL',
  phone: '+201001234567',
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    configureDependencies();
  });

  testWidgets('Splash completes once and cancels its timer when disposed', (
    tester,
  ) async {
    _useReferencePhoneSize(tester);
    var finishedCount = 0;

    await tester.pumpWidget(
      MaterialApp(home: SplashView(onFinished: () => finishedCount++)),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));

    expect(finishedCount, 1);

    var disposedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SplashView(
          key: const ValueKey('disposable-splash'),
          onFinished: () => disposedCount++,
        ),
      ),
    );

    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump(const Duration(seconds: 2));

    expect(disposedCount, 0);
  });

  testWidgets('Onboarding Skip invokes completion once', (tester) async {
    _useReferencePhoneSize(tester);
    var finishedCount = 0;

    await tester.pumpWidget(
      MaterialApp(home: OnboardingView(onComplete: () => finishedCount++)),
    );

    await tester.pump();

    await tester.tap(find.text('Skip'));
    await tester.pump();

    await tester.tap(find.text('Skip'));
    await tester.pump();

    expect(finishedCount, 1);
  });

  testWidgets('Login rejects invalid email and accepts a numeric password', (
    tester,
  ) async {
    _useReferencePhoneSize(tester);

    String? submittedEmail;
    String? submittedPassword;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginView(
          onLogin: (email, password) {
            submittedEmail = email;
            submittedPassword = password;
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);

    await tester.enterText(fields.at(0), 'invalid-address');
    await tester.enterText(fields.at(1), '12345678');
    await tester.tap(find.text('Log In').first);
    await tester.pumpAndSettle();

    expect(submittedEmail, isNull);
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'user@example.com');
    await tester.pump();
    await tester.tap(find.text('Log In').first);
    await tester.pump();

    expect(submittedEmail, 'user@example.com');
    expect(submittedPassword, '12345678');
  });

  testWidgets('Citizen Signup accepts numeric password when fields are valid', (
    tester,
  ) async {
    _useReferencePhoneSize(tester);

    final repository = FakeCitizenAuthRepository();
    final cubit = CitizenSignupCubit(repository: repository);

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const CitizenSignupViewBody(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);

    await tester.enterText(fields.at(0), 'Ayman Beshoy');
    await tester.enterText(fields.at(1), 'ayman@example.com');
    await tester.enterText(fields.at(3), '12345678');
    await tester.enterText(fields.at(4), '12345678');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(repository.submittedPassword, '12345678');

    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });

  testWidgets('Profile keeps an edited draft during same-account refresh', (
    tester,
  ) async {
    _useReferencePhoneSize(tester);

    await tester.pumpWidget(
      MaterialApp(home: CitizenProfileView(user: _profile())),
    );

    await tester.pumpAndSettle();

    final nameField = find.byType(TextFormField).first;

    await tester.enterText(nameField, 'Local Draft');
    await tester.pump();

    await tester.pumpWidget(
      MaterialApp(
        home: CitizenProfileView(user: _profile(fullName: 'Server Refresh')),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      tester.widget<TextFormField>(nameField).controller!.text,
      'Local Draft',
    );
    expect(find.text('Server Refresh'), findsOneWidget);
  });
}
