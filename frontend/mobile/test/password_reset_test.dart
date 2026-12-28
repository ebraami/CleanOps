import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:clean_ops/features/auth/data/datasources/password_reset_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/password_reset_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/password_reset_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';
import 'package:clean_ops/features/auth/presentation/models/password_reset_args.dart';
import 'package:clean_ops/features/auth/presentation/view/check_email_view.dart';
import 'package:clean_ops/features/auth/presentation/view/forgot_password_view.dart';
import 'package:clean_ops/features/auth/presentation/view/reset_password_success_view.dart';
import 'package:clean_ops/features/auth/presentation/view/reset_password_view.dart';
import 'package:clean_ops/features/auth/presentation/view/verify_reset_code_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class _FakeApiConsumer implements ApiConsumer {
  final List<(String method, String path, Object? data)> calls = [];
  Response<dynamic> Function(String method, String path, Object? data)? handler;

  @override
  Future<Response> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    calls.add(('POST', path, data));
    return handler!('POST', path, data);
  }

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) => throw UnimplementedError();

  @override
  Future<Response> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) => throw UnimplementedError();

  @override
  Future<Response> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) => throw UnimplementedError();

  @override
  Future<Response> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) => throw UnimplementedError();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PasswordResetRemoteDataSourceImpl & Repository', () {
    test('calls forgot, verify-code, and reset-password endpoints', () async {
      final api = _FakeApiConsumer()
        ..handler = (method, path, data) {
          if (path == ApiEndpoint.forgotPassword) {
            return Response(
              requestOptions: RequestOptions(path: path),
              statusCode: 200,
              data: {'sent': true, 'message': 'Code sent to inbox.'},
            );
          }
          if (path == ApiEndpoint.verifyResetCode) {
            return Response(
              requestOptions: RequestOptions(path: path),
              statusCode: 200,
              data: {'resetToken': 'reset-jwt-abc'},
            );
          }
          return Response(
            requestOptions: RequestOptions(path: path),
            statusCode: 204,
          );
        };

      final repo = PasswordResetRepositoryImpl(
        remoteDataSource: PasswordResetRemoteDataSourceImpl(apiConsumer: api),
      );

      final message = await repo.requestResetCode('  user@cleanops.io  ');
      expect(message, 'Code sent to inbox.');

      final token = await repo.verifyResetCode(
        email: 'user@cleanops.io',
        code: '123456',
      );
      expect(token, 'reset-jwt-abc');

      await repo.resetPassword(
        resetToken: 'reset-jwt-abc',
        newPassword: 'NewPassword1!',
      );

      expect(api.calls.map((c) => c.$2), [
        ApiEndpoint.forgotPassword,
        ApiEndpoint.verifyResetCode,
        ApiEndpoint.resetPassword,
      ]);
      expect(api.calls[0].$3, {'email': 'user@cleanops.io'});
      expect(api.calls[1].$3, {'email': 'user@cleanops.io', 'code': '123456'});
      expect(api.calls[2].$3, {
        'resetToken': 'reset-jwt-abc',
        'newPassword': 'NewPassword1!',
      });
    });

    test('translates 429 RATE_LIMIT_EXCEEDED and 400 INVALID_RESET_CODE', () async {
      final api = _FakeApiConsumer();
      final repo = PasswordResetRepositoryImpl(
        remoteDataSource: PasswordResetRemoteDataSourceImpl(apiConsumer: api),
      );

      api.handler = (_, path, _) => throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 429,
          data: {
            'code': 'RATE_LIMIT_EXCEEDED',
            'detail': 'Too many requests from this IP.',
          },
        ),
      );

      await expectLater(
        () => repo.requestResetCode('user@cleanops.io'),
        throwsA(
          isA<PasswordResetException>().having(
            (e) => e.isRateLimited,
            'isRateLimited',
            isTrue,
          ),
        ),
      );

      api.handler = (_, path, _) => throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: 400,
          data: {
            'code': 'INVALID_RESET_CODE',
            'detail': 'Verification code expired or incorrect.',
          },
        ),
      );

      await expectLater(
        () => repo.verifyResetCode(email: 'user@cleanops.io', code: '000000'),
        throwsA(
          isA<PasswordResetException>()
              .having((e) => e.isInvalidCode, 'isInvalidCode', isTrue)
              .having(
                (e) => e.message,
                'message',
                'Verification code expired or incorrect.',
              ),
        ),
      );
    });
  });

  group('PasswordResetCubit & Views', () {
    test('validates 6-digit format before calling repository', () async {
      final api = _FakeApiConsumer();
      final repo = PasswordResetRepositoryImpl(
        remoteDataSource: PasswordResetRemoteDataSourceImpl(apiConsumer: api),
      );
      final cubit = PasswordResetCubit(
        repository: repo,
        startCooldownOnSuccess: false,
      );
      addTearDown(cubit.close);

      final result = await cubit.verifyCode(
        email: 'user@cleanops.io',
        code: '123',
      );
      expect(result, isNull);
      expect(cubit.state.isInvalidCode, isTrue);
      expect(api.calls, isEmpty);
    });

    testWidgets('full forgot -> check-email -> verify -> reset -> success flow', (
      tester,
    ) async {
      final api = _FakeApiConsumer()
        ..handler = (_, path, _) {
          if (path == ApiEndpoint.forgotPassword) {
            return Response(
              requestOptions: RequestOptions(path: path),
              statusCode: 200,
              data: {'sent': true, 'message': 'Reset code sent.'},
            );
          }
          if (path == ApiEndpoint.verifyResetCode) {
            return Response(
              requestOptions: RequestOptions(path: path),
              statusCode: 200,
              data: {'resetToken': 'tok-999'},
            );
          }
          return Response(
            requestOptions: RequestOptions(path: path),
            statusCode: 204,
          );
        };
      final repo = PasswordResetRepositoryImpl(
        remoteDataSource: PasswordResetRemoteDataSourceImpl(apiConsumer: api),
      );

      final router = GoRouter(
        initialLocation: '/auth/forgot-password',
        routes: [
          GoRoute(path: '/login', builder: (_, _) => const Text('LoginScreen')),
          GoRoute(
            path: '/auth/forgot-password',
            builder: (_, _) => BlocProvider(
              create: (_) => PasswordResetCubit(
                repository: repo,
                startCooldownOnSuccess: false,
              ),
              child: const ForgotPasswordView(),
            ),
          ),
          GoRoute(
            path: '/auth/forgot-password/check-email',
            builder: (_, state) {
              final args = state.extra as PasswordResetArgs;
              return BlocProvider(
                create: (_) => PasswordResetCubit(
                  repository: repo,
                  initialEmail: args.email,
                  initialInfoMessage: args.serverMessage,
                  startCooldownOnSuccess: false,
                ),
                child: CheckEmailView(args: args),
              );
            },
          ),
          GoRoute(
            path: '/auth/reset-password/verify-code',
            builder: (_, state) {
              final args = state.extra as PasswordResetArgs;
              return BlocProvider(
                create: (_) => PasswordResetCubit(
                  repository: repo,
                  initialEmail: args.email,
                  startCooldownOnSuccess: false,
                ),
                child: VerifyResetCodeView(args: args),
              );
            },
          ),
          GoRoute(
            path: '/auth/reset-password',
            builder: (_, state) {
              final args = state.extra as PasswordResetArgs;
              return BlocProvider(
                create: (_) => PasswordResetCubit(
                  repository: repo,
                  initialEmail: args.email,
                  initialResetToken: args.resetToken,
                  startCooldownOnSuccess: false,
                ),
                child: ResetPasswordView(args: args),
              );
            },
          ),
          GoRoute(
            path: '/auth/reset-password/success',
            builder: (_, _) => const ResetPasswordSuccessView(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, 'nadia@cleanops.io');
      await tester.pump();
      await tester.tap(find.text('Send Reset Code'));
      await tester.pumpAndSettle();

      expect(find.text('Check Your Email'), findsOneWidget);
      await tester.tap(find.text('Enter 6-Digit Code'));
      await tester.pumpAndSettle();

      expect(find.text('Verify Reset Code'), findsOneWidget);
      final otpFields = find.byType(TextFormField);
      expect(otpFields, findsNWidgets(6));
      await tester.enterText(otpFields.first, '654321');
      await tester.pump();
      await tester.tap(find.text('Verify Code'));
      await tester.pumpAndSettle();

      expect(find.text('Set New Password'), findsOneWidget);
      final pwFields = find.byType(TextFormField);
      await tester.enterText(pwFields.at(0), 'StrongPass123!');
      await tester.enterText(pwFields.at(1), 'StrongPass123!');
      await tester.pump();
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(find.text('Password Updated'), findsOneWidget);
      await tester.tap(find.text('Back to Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('LoginScreen'), findsOneWidget);
    });
  });
}
