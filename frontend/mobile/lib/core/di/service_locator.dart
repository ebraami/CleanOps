import 'package:get_it/get_it.dart';

import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/dio_consumer.dart';
import 'package:clean_ops/core/storage/token_storage.dart';

// Citizen Registration
import 'package:clean_ops/features/auth/data/datasources/citizen_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/citizen_auth_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';

// Company Application
import 'package:clean_ops/features/auth/data/datasources/company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/company_application_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';

// Withdraw Company Application
import 'package:clean_ops/features/auth/data/datasources/withdraw_company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/withdraw_company_application_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/withdraw_company_application_repository.dart';

// Login
import 'package:clean_ops/features/auth/data/datasources/login_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/login_repository_impl.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';

// Staff Auth - Invite Code
import 'package:clean_ops/features/auth/data/datasources/staff_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/staff_auth_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';

// Profile - User & Delete Account
import 'package:clean_ops/features/profile/data/datasources/delete_account_remote_data_source.dart';
import 'package:clean_ops/features/profile/data/datasources/user_remote_data_source.dart';
import 'package:clean_ops/features/profile/data/repositories/delete_account_repository_impl.dart';
import 'package:clean_ops/features/profile/data/repositories/user_repository_impl.dart';
import 'package:clean_ops/features/profile/domain/repositories/delete_account_repository.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_cubit.dart';

// Citizen Live API
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';

// Shared Ops/Crew Foundation
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';

// Other Cubits
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';

final getIt = GetIt.instance;

void configureDependencies() {
  // Secure Storage
  if (!getIt.isRegistered<TokenStorage>()) {
    getIt.registerLazySingleton<TokenStorage>(() => const TokenStorage());
  }

  // Network
  if (!getIt.isRegistered<ApiConsumer>()) {
    getIt.registerLazySingleton<ApiConsumer>(
      () => DioConsumer(tokenStorage: getIt<TokenStorage>()),
    );
  }

  // Citizen Registration Remote Data Source
  if (!getIt.isRegistered<CitizenAuthRemoteDataSource>()) {
    getIt.registerLazySingleton<CitizenAuthRemoteDataSource>(
      () => CitizenAuthRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  // Citizen Registration Repository
  if (!getIt.isRegistered<CitizenAuthRepository>()) {
    getIt.registerLazySingleton<CitizenAuthRepository>(
      () => CitizenAuthRepositoryImpl(
        remoteDataSource: getIt<CitizenAuthRemoteDataSource>(),
      ),
    );
  }

  // Company Application Remote Data Source
  if (!getIt.isRegistered<CompanyApplicationRemoteDataSource>()) {
    getIt.registerLazySingleton<CompanyApplicationRemoteDataSource>(
      () => CompanyApplicationRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  // Company Application Repository
  if (!getIt.isRegistered<CompanyApplicationRepository>()) {
    getIt.registerLazySingleton<CompanyApplicationRepository>(
      () => CompanyApplicationRepositoryImpl(
        remoteDataSource: getIt<CompanyApplicationRemoteDataSource>(),
      ),
    );
  }

  // Withdraw Company Application Remote Data Source
  if (!getIt.isRegistered<WithdrawCompanyApplicationRemoteDataSource>()) {
    getIt.registerLazySingleton<WithdrawCompanyApplicationRemoteDataSource>(
      () => WithdrawCompanyApplicationRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  // Withdraw Company Application Repository
  if (!getIt.isRegistered<WithdrawCompanyApplicationRepository>()) {
    getIt.registerLazySingleton<WithdrawCompanyApplicationRepository>(
      () => WithdrawCompanyApplicationRepositoryImpl(
        remoteDataSource: getIt<WithdrawCompanyApplicationRemoteDataSource>(),
      ),
    );
  }

  // Login Remote Data Source
  if (!getIt.isRegistered<LoginRemoteDataSource>()) {
    getIt.registerLazySingleton<LoginRemoteDataSource>(
      () => LoginRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  // Login Repository
  if (!getIt.isRegistered<LoginRepository>()) {
    getIt.registerLazySingleton<LoginRepository>(
      () =>
          LoginRepositoryImpl(remoteDataSource: getIt<LoginRemoteDataSource>()),
    );
  }

  // Staff Auth Remote Data Source
  if (!getIt.isRegistered<StaffAuthRemoteDataSource>()) {
    getIt.registerLazySingleton<StaffAuthRemoteDataSource>(
      () => StaffAuthRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  // Staff Auth Repository
  if (!getIt.isRegistered<StaffAuthRepository>()) {
    getIt.registerLazySingleton<StaffAuthRepository>(
      () => StaffAuthRepositoryImpl(
        remoteDataSource: getIt<StaffAuthRemoteDataSource>(),
      ),
    );
  }

  // Google Identity
  if (!getIt.isRegistered<GoogleIdentityService>()) {
    getIt.registerLazySingleton<GoogleIdentityService>(
      () => GoogleSignInIdentityService(),
    );
  }

  // Delete Account Remote Data Source
  if (!getIt.isRegistered<DeleteAccountRemoteDataSource>()) {
    getIt.registerLazySingleton<DeleteAccountRemoteDataSource>(
      () =>
          DeleteAccountRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  // Delete Account Repository
  if (!getIt.isRegistered<DeleteAccountRepository>()) {
    getIt.registerLazySingleton<DeleteAccountRepository>(
      () => DeleteAccountRepositoryImpl(
        remoteDataSource: getIt<DeleteAccountRemoteDataSource>(),
      ),
    );
  }

  // User Remote Data Source
  if (!getIt.isRegistered<UserRemoteDataSource>()) {
    getIt.registerLazySingleton<UserRemoteDataSource>(
      () => UserRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  // User Repository
  if (!getIt.isRegistered<UserRepository>()) {
    getIt.registerLazySingleton<UserRepository>(
      () => UserRepositoryImpl(remoteDataSource: getIt<UserRemoteDataSource>()),
    );
  }

  // Citizen Remote Data Source & Repositories
  if (!getIt.isRegistered<CitizenRemoteDataSource>()) {
    getIt.registerLazySingleton<CitizenRemoteDataSource>(
      () => CitizenRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<CitizenReportsRepository>()) {
    getIt.registerLazySingleton<CitizenReportsRepository>(
      () => CitizenReportsRepository(
        CitizenReportsMockDataSource(initialReports: const []),
        remoteDataSource: getIt<CitizenRemoteDataSource>(),
      ),
    );
  }

  if (!getIt.isRegistered<CitizenTicketsRepository>()) {
    getIt.registerLazySingleton<CitizenTicketsRepository>(
      () => CitizenTicketsRepository(
        CitizenTicketsMockDataSource(tickets: const []),
        remoteDataSource: getIt<CitizenRemoteDataSource>(),
      ),
    );
  }

  if (!getIt.isRegistered<LocationService>()) {
    getIt.registerLazySingleton<LocationService>(
      () => const GeolocatorLocationService(),
    );
  }

  if (!getIt.isRegistered<PhotoPickerService>()) {
    getIt.registerLazySingleton<PhotoPickerService>(
      () => ImagePickerPhotoService(),
    );
  }

  // Shared Assignment/Proof repository: one in-memory instance for Ops + Crew.
  if (!getIt.isRegistered<SharedAssignmentRepository>()) {
    getIt.registerLazySingleton<SharedAssignmentRepository>(
      () => SharedAssignmentRepository(SharedAssignmentMockDataSource.seeded()),
      dispose: (repository) => repository.dispose(),
    );
  }

  // Cubits
  if (!getIt.isRegistered<LoginFormCubit>()) {
    getIt.registerFactory<LoginFormCubit>(() => LoginFormCubit());
  }

  if (!getIt.isRegistered<AuthLoginCubit>()) {
    getIt.registerFactory<AuthLoginCubit>(
      () => AuthLoginCubit(
        repository: getIt<LoginRepository>(),
        tokenStorage: getIt<TokenStorage>(),
        googleIdentityService: getIt<GoogleIdentityService>(),
      ),
    );
  }

  if (!getIt.isRegistered<CitizenSignupCubit>()) {
    getIt.registerFactory<CitizenSignupCubit>(
      () => CitizenSignupCubit(
        repository: getIt<CitizenAuthRepository>(),
        tokenStorage: getIt<TokenStorage>(),
        loginRepository: getIt<LoginRepository>(),
        googleIdentityService: getIt<GoogleIdentityService>(),
      ),
    );
  }

  if (!getIt.isRegistered<StaffAuthCubit>()) {
    getIt.registerFactory<StaffAuthCubit>(
      () => StaffAuthCubit(
        repository: getIt<StaffAuthRepository>(),
        tokenStorage: getIt<TokenStorage>(),
      ),
    );
  }

  if (!getIt.isRegistered<DeleteAccountCubit>()) {
    getIt.registerFactory<DeleteAccountCubit>(
      () => DeleteAccountCubit(
        repository: getIt<DeleteAccountRepository>(),
        tokenStorage: getIt<TokenStorage>(),
      ),
    );
  }

  if (!getIt.isRegistered<ProfileCubit>()) {
    getIt.registerFactoryParam<ProfileCubit, ProfileDisplayData, void>(
      (user, _) => ProfileCubit(user),
    );
  }

  if (!getIt.isRegistered<CompanyApplicationCubit>()) {
    getIt.registerFactory<CompanyApplicationCubit>(
      () => CompanyApplicationCubit(
        repository: getIt<CompanyApplicationRepository>(),
        tokenStorage: getIt<TokenStorage>(),
      ),
    );
  }
}
