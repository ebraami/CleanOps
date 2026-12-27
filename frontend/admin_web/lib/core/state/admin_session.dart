import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/network/admin_api_client.dart';
import 'package:flutter/foundation.dart';

class AdminSession extends ChangeNotifier {
  AdminSession({required this.api, this.onSignedOut}) {
    api.onUnauthorized = handleUnauthorized;
  }

  final AdminApiClient api;
  final VoidCallback? onSignedOut;

  AdminUser? _user;
  String? _accessToken;
  int _pendingApplicationsCount = 0;
  int _generation = 0;
  bool _sessionExpired = false;
  final Map<String, String> _issuedInviteCodes = {};

  AdminUser? get user => _user;
  int get generation => _generation;
  bool get sessionExpired => _sessionExpired;
  bool get isAuthenticated =>
      _user != null && _accessToken != null && _accessToken!.isNotEmpty;
  int get pendingApplicationsCount => _pendingApplicationsCount;

  String? inviteCodeForCompany(String companyId) =>
      _issuedInviteCodes[companyId];

  void rememberInviteCode(String companyId, String inviteCode) {
    if (companyId.isEmpty || inviteCode.isEmpty) return;
    _issuedInviteCodes[companyId] = inviteCode;
    notifyListeners();
  }

  void setPendingApplicationsCount(int count, {int? forGeneration}) {
    if (forGeneration != null && forGeneration != _generation) return;
    if (!isAuthenticated) return;
    if (_pendingApplicationsCount == count) return;
    _pendingApplicationsCount = count;
    notifyListeners();
  }

  Future<bool> restoreWithToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) return false;
    api.setAccessToken(trimmed);
    try {
      final me = await api.getMe();
      if (me.role != 'PLATFORM_ADMIN' || me.accountStatus != 'ACTIVE') {
        api.setAccessToken(null);
        return false;
      }
      _accessToken = trimmed;
      _user = me;
      _sessionExpired = false;
      _generation++;
      notifyListeners();
      return true;
    } catch (_) {
      api.setAccessToken(null);
      return false;
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final response = await api.login(email: email, password: password);
    if (response.user.role != 'PLATFORM_ADMIN') {
      throw const ApiFailure(
        code: 'RBAC_ACCESS_DENIED',
        message:
            'This console is for Platform Admins only. Please use the CleanOps mobile app instead.',
        statusCode: 403,
      );
    }
    if (response.user.accountStatus != 'ACTIVE') {
      throw ApiFailure(
        code: 'ACCOUNT_INACTIVE',
        message:
            'Your account status (${response.user.accountStatus}) cannot access the Admin Console.',
        statusCode: 403,
      );
    }
    _accessToken = response.accessToken;
    _user = response.user;
    _sessionExpired = false;
    _generation++;
    api.setAccessToken(_accessToken);
    notifyListeners();
  }

  void updateUser(AdminUser updated) {
    if (!isAuthenticated) return;
    _user = updated;
    notifyListeners();
  }

  void handleUnauthorized() {
    if (!isAuthenticated) return;
    _sessionExpired = true;
    signOut(preserveExpiredFlag: true);
  }

  void clearSessionExpired() {
    if (!_sessionExpired) return;
    _sessionExpired = false;
    notifyListeners();
  }

  void signOut({bool preserveExpiredFlag = false}) {
    _generation++;
    _accessToken = null;
    _user = null;
    _pendingApplicationsCount = 0;
    if (!preserveExpiredFlag) _sessionExpired = false;
    _issuedInviteCodes.clear();
    api.setAccessToken(null);
    onSignedOut?.call();
    notifyListeners();
  }
}
