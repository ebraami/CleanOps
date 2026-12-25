class ApiEndpoint {
  static const String baseUrl = String.fromEnvironment(
    'CLEANOPS_API_URL',
    defaultValue: 'https://cleanops-api.fortilabenv.workers.dev',
  );

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '231352215624-26rp70vrrmeeqvucfq5b93vc813bokjm.apps.googleusercontent.com',
  );

  // Authentication
  static const String registerCitizen = '/api/v1/auth/register/citizen';
  static const String registerCompanyApplication =
      '/api/v1/auth/register/company-application';
  static const String login = '/api/v1/auth/login';
  static const String googleAuth = '/api/v1/auth/google';
  static const String forgotPassword = '/api/v1/auth/forgot-password';
  static const String verifyResetCode = '/api/v1/auth/reset-password/verify-code';
  static const String resetPassword = '/api/v1/auth/reset-password';

  // Staff Registration
  static const String validateInviteCode = '/api/v1/auth/invite-code/validate';
  static const String registerStaff = '/api/v1/auth/register/staff';

  // User
  static const String currentUser = '/api/v1/users/me';
  static const String deleteCurrentUser = currentUser;

  // Company Application
  static const String myApplication = '/api/v1/applications/me';
  static const String withdrawCompanyApplication =
      '/api/v1/applications/me/withdraw';

  // Citizen Reports, Storage, Area Stats & Tickets
  static const String storageUploadGrant = '/api/v1/storage/upload-grant';
  static const String reports = '/api/v1/reports';
  static const String areaStats = '/api/v1/stats/area';
  static const String tickets = '/api/v1/tickets';

  // Company, Ops & Field Crew
  static const String companyMe = '/api/v1/companies/me';
  static const String companyRegenerateInviteCode =
      '/api/v1/companies/me/invite-code/regenerate';
  static const String companyStaff = '/api/v1/companies/me/staff';
  static const String teams = '/api/v1/teams';
  static const String areas = '/api/v1/areas';
  static const String assignments = '/api/v1/assignments';
  static const String assignmentProofs = '/api/v1/proofs';

  static const Duration connectTimeout = Duration(seconds: 20);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
