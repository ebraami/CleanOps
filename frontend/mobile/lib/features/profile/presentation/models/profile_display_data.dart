class ProfileDisplayData {
  const ProfileDisplayData({
    required this.fullName,
    required this.email,
    required this.role,
    required this.accountStatus,
    required this.authProvider,
    this.phone,
    this.companyName,
    this.teamName,
  });

  final String fullName;
  final String email;
  final String role;
  final String accountStatus;
  final String authProvider;
  final String? phone;
  final String? companyName;
  final String? teamName;

  static String formatRole(String raw) => switch (raw.toUpperCase()) {
    'CITIZEN' => 'Citizen',
    'COMPANY_MANAGER' => 'Company Manager',
    'OPERATIONS_MANAGER' => 'Operations Manager',
    'TEAM_MEMBER' => 'Team Member',
    'PLATFORM_ADMIN' => 'Platform Admin',
    _ => raw.replaceAll('_', ' '),
  };

  static String formatStatus(String raw) => switch (raw.toUpperCase()) {
    'ACTIVE' => 'Active',
    'PENDING_APPROVAL' => 'Pending Approval',
    'SUSPENDED' => 'Suspended',
    'REJECTED' => 'Rejected',
    'DELETED' => 'Deleted',
    '—' || '' => '—',
    _ => raw.replaceAll('_', ' '),
  };

  static String formatProvider(String raw) => switch (raw.toUpperCase()) {
    'LOCAL' => 'Email & Password',
    'GOOGLE' => 'Google',
    '—' || '' => '—',
    _ => raw.replaceAll('_', ' '),
  };
}
