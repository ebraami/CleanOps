class ApiEndpoint {
  static const String baseUrl = 'https://cleanops-api.fortilabenv.workers.dev';

  // Authentication
  static const String registerCitizen = '/api/v1/auth/register/citizen';
  static const String registerCompanyApplication =
      '/api/v1/auth/register/company-application';
  static const String login = '/api/v1/auth/login';

  // Staff Registration
  static const String validateInviteCode = '/api/v1/auth/invite-code/validate';
  static const String registerStaff = '/api/v1/auth/register/staff';

  // User
  static const String deleteCurrentUser = '/api/v1/users/me';

  // Company Application
  static const String withdrawCompanyApplication =
      '/api/v1/applications/me/withdraw';

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
