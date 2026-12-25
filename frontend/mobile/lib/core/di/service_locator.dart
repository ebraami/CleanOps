import 'package:clean_ops/features/company/presentation/cubit/company_reports_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_tickets_cubit.dart';
import 'package:get_it/get_it.dart';

import 'package:clean_ops/core/network/api_consumer.dart';
import 'package:clean_ops/core/network/dio_consumer.dart';
import 'package:clean_ops/core/storage/token_storage.dart';

// Auth - Citizen Registration
import 'package:clean_ops/features/auth/data/datasources/citizen_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/citizen_auth_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/citizen_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/citizen_signup_cubit.dart';

// Auth - Company Application
import 'package:clean_ops/features/auth/data/datasources/company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/company_application_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/company_application_repository.dart';
import 'package:clean_ops/features/auth/company_application/presentation/cubit/company_application_cubit.dart';

// Auth - Withdraw Company Application
import 'package:clean_ops/features/auth/data/datasources/withdraw_company_application_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/withdraw_company_application_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/withdraw_company_application_repository.dart';

// Auth - Login
import 'package:clean_ops/features/auth/data/datasources/login_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/login_repository_impl.dart';
import 'package:clean_ops/features/auth/data/services/google_identity_service.dart';
import 'package:clean_ops/features/auth/domain/repositories/login_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/auth_login_cubit.dart';
import 'package:clean_ops/features/auth/presentation/cubit/login_form_cubit.dart';

// Auth - Staff
import 'package:clean_ops/features/auth/data/datasources/staff_auth_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/staff_auth_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/staff_auth_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/staff_auth_cubit.dart';

// Profile
import 'package:clean_ops/features/profile/data/datasources/delete_account_remote_data_source.dart';
import 'package:clean_ops/features/profile/data/datasources/user_remote_data_source.dart';
import 'package:clean_ops/features/profile/data/repositories/delete_account_repository_impl.dart';
import 'package:clean_ops/features/profile/data/repositories/user_repository_impl.dart';
import 'package:clean_ops/features/profile/domain/repositories/delete_account_repository.dart';
import 'package:clean_ops/features/profile/domain/repositories/user_repository.dart';
import 'package:clean_ops/features/profile/presentation/cubit/delete_account_cubit.dart';
import 'package:clean_ops/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:clean_ops/features/profile/presentation/models/profile_display_data.dart';

// Citizen
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_remote_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
import 'package:clean_ops/features/citizen/shared/data/repositories/citizen_reports_repository.dart';
import 'package:clean_ops/features/citizen/tickets/data/datasources/citizen_tickets_mock_data_source.dart';
import 'package:clean_ops/features/citizen/tickets/data/repositories/citizen_tickets_repository.dart';

// Auth - Password Reset
import 'package:clean_ops/features/auth/data/datasources/password_reset_remote_data_source.dart';
import 'package:clean_ops/features/auth/data/repositories/password_reset_repository_impl.dart';
import 'package:clean_ops/features/auth/domain/repositories/password_reset_repository.dart';
import 'package:clean_ops/features/auth/presentation/cubit/password_reset_cubit.dart';

// Company Manager
import 'package:clean_ops/features/company/data/datasources/company_manager_remote_data_source.dart';
import 'package:clean_ops/features/company/data/repositories/company_manager_repository.dart';
import 'package:clean_ops/features/company/data/repositories/remote_company_manager_repository.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_dashboard_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_profile_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_staff_cubit.dart';
import 'package:clean_ops/features/company/presentation/cubit/company_teams_cubit.dart';

// Shared Ops/Crew Foundation
import 'package:clean_ops/shared/data/datasources/shared_assignment_mock_data_source.dart';
import 'package:clean_ops/shared/data/datasources/shared_assignment_remote_data_source.dart';
import 'package:clean_ops/shared/data/repositories/shared_assignment_repository.dart';

final getIt = GetIt.instance;

void configureDependencies() {
  // ---------------------------------------------------------------------------
  // Secure Storage
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<TokenStorage>()) {
    getIt.registerLazySingleton<TokenStorage>(() => const TokenStorage());
  }

  // ---------------------------------------------------------------------------
  // Network
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<ApiConsumer>()) {
    getIt.registerLazySingleton<ApiConsumer>(
      () => DioConsumer(tokenStorage: getIt<TokenStorage>()),
    );
  }

  // ---------------------------------------------------------------------------
  // Auth - Citizen Registration
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<CitizenAuthRemoteDataSource>()) {
    getIt.registerLazySingleton<CitizenAuthRemoteDataSource>(
      () => CitizenAuthRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<CitizenAuthRepository>()) {
    getIt.registerLazySingleton<CitizenAuthRepository>(
      () => CitizenAuthRepositoryImpl(
        remoteDataSource: getIt<CitizenAuthRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Auth - Company Application
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<CompanyApplicationRemoteDataSource>()) {
    getIt.registerLazySingleton<CompanyApplicationRemoteDataSource>(
      () => CompanyApplicationRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  if (!getIt.isRegistered<CompanyApplicationRepository>()) {
    getIt.registerLazySingleton<CompanyApplicationRepository>(
      () => CompanyApplicationRepositoryImpl(
        remoteDataSource: getIt<CompanyApplicationRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Auth - Withdraw Company Application
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<WithdrawCompanyApplicationRemoteDataSource>()) {
    getIt.registerLazySingleton<WithdrawCompanyApplicationRemoteDataSource>(
      () => WithdrawCompanyApplicationRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  if (!getIt.isRegistered<WithdrawCompanyApplicationRepository>()) {
    getIt.registerLazySingleton<WithdrawCompanyApplicationRepository>(
      () => WithdrawCompanyApplicationRepositoryImpl(
        remoteDataSource: getIt<WithdrawCompanyApplicationRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Auth - Login
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<LoginRemoteDataSource>()) {
    getIt.registerLazySingleton<LoginRemoteDataSource>(
      () => LoginRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<LoginRepository>()) {
    getIt.registerLazySingleton<LoginRepository>(
      () =>
          LoginRepositoryImpl(remoteDataSource: getIt<LoginRemoteDataSource>()),
    );
  }

  if (!getIt.isRegistered<GoogleIdentityService>()) {
    getIt.registerLazySingleton<GoogleIdentityService>(
      () => GoogleSignInIdentityService(),
    );
  }

  // ---------------------------------------------------------------------------
  // Auth - Staff
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<StaffAuthRemoteDataSource>()) {
    getIt.registerLazySingleton<StaffAuthRemoteDataSource>(
      () => StaffAuthRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<StaffAuthRepository>()) {
    getIt.registerLazySingleton<StaffAuthRepository>(
      () => StaffAuthRepositoryImpl(
        remoteDataSource: getIt<StaffAuthRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Profile - Delete Account
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<DeleteAccountRemoteDataSource>()) {
    getIt.registerLazySingleton<DeleteAccountRemoteDataSource>(
      () =>
          DeleteAccountRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<DeleteAccountRepository>()) {
    getIt.registerLazySingleton<DeleteAccountRepository>(
      () => DeleteAccountRepositoryImpl(
        remoteDataSource: getIt<DeleteAccountRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Profile - User
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<UserRemoteDataSource>()) {
    getIt.registerLazySingleton<UserRemoteDataSource>(
      () => UserRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<UserRepository>()) {
    getIt.registerLazySingleton<UserRepository>(
      () => UserRepositoryImpl(remoteDataSource: getIt<UserRemoteDataSource>()),
    );
  }

  // ---------------------------------------------------------------------------
  // Citizen - Data Sources & Repositories
  // ---------------------------------------------------------------------------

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

  // ---------------------------------------------------------------------------
  // Auth - Password Reset
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<PasswordResetRemoteDataSource>()) {
    getIt.registerLazySingleton<PasswordResetRemoteDataSource>(
      () => PasswordResetRemoteDataSourceImpl(apiConsumer: getIt<ApiConsumer>()),
    );
  }

  if (!getIt.isRegistered<PasswordResetRepository>()) {
    getIt.registerLazySingleton<PasswordResetRepository>(
      () => PasswordResetRepositoryImpl(
        remoteDataSource: getIt<PasswordResetRemoteDataSource>(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Shared Ops/Crew Foundation
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<SharedAssignmentRemoteDataSource>()) {
    getIt.registerLazySingleton<SharedAssignmentRemoteDataSource>(
      () => SharedAssignmentRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  if (!getIt.isRegistered<SharedAssignmentRepository>()) {
    getIt.registerLazySingleton<SharedAssignmentRepository>(
      () => SharedAssignmentRepository(
        SharedAssignmentMockDataSource.empty(),
        remoteDataSource: getIt<SharedAssignmentRemoteDataSource>(),
      ),
      dispose: (repository) => repository.dispose(),
    );
  }

  // ---------------------------------------------------------------------------
  // Company Manager
  // ---------------------------------------------------------------------------

  if (!getIt.isRegistered<CompanyManagerRemoteDataSource>()) {
    getIt.registerLazySingleton<CompanyManagerRemoteDataSource>(
      () => CompanyManagerRemoteDataSourceImpl(
        apiConsumer: getIt<ApiConsumer>(),
      ),
    );
  }

  if (!getIt.isRegistered<CompanyManagerRepository>()) {
    getIt.registerLazySingleton<CompanyManagerRepository>(
      () => RemoteCompanyManagerRepository(
        remoteDataSource: getIt<CompanyManagerRemoteDataSource>(),
      ),
      dispose: (repository) {
        if (repository is RemoteCompanyManagerRepository) {
          repository.dispose();
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Cubits
  // ---------------------------------------------------------------------------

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

  if (!getIt.isRegistered<PasswordResetCubit>()) {
    getIt.registerFactory<PasswordResetCubit>(
      () => PasswordResetCubit(repository: getIt<PasswordResetRepository>()),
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

  // Company Manager Cubits

  if (!getIt.isRegistered<CompanyDashboardCubit>()) {
    getIt.registerFactory<CompanyDashboardCubit>(
      () => CompanyDashboardCubit(getIt<CompanyManagerRepository>()),
    );
  }

  if (!getIt.isRegistered<CompanyProfileCubit>()) {
    getIt.registerFactory<CompanyProfileCubit>(
      () => CompanyProfileCubit(getIt<CompanyManagerRepository>()),
    );
  }

  if (!getIt.isRegistered<CompanyStaffCubit>()) {
    getIt.registerFactory<CompanyStaffCubit>(
      () => CompanyStaffCubit(getIt<CompanyManagerRepository>()),
    );
  }

  if (!getIt.isRegistered<CompanyTeamsCubit>()) {
    getIt.registerFactory<CompanyTeamsCubit>(
      () => CompanyTeamsCubit(getIt<CompanyManagerRepository>()),
    );
  }

  if (!getIt.isRegistered<CompanyReportsCubit>()) {
    getIt.registerFactory<CompanyReportsCubit>(
      () => CompanyReportsCubit(getIt<CompanyManagerRepository>()),
    );
  }
  if (!getIt.isRegistered<CompanyTicketsCubit>()) {
    getIt.registerFactory<CompanyTicketsCubit>(
      () => CompanyTicketsCubit(getIt<CompanyManagerRepository>()),
    );
  }
}
