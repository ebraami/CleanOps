class ProfileDisplayData {
  const ProfileDisplayData({required this.fullName, required this.email, required this.role, required this.accountStatus, required this.authProvider, this.phone});
  final String fullName;
  final String email;
  final String role;
  final String accountStatus;
  final String authProvider;
  final String? phone;
}