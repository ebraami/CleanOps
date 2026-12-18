import 'package:cleanops_admin_web/core/models/admin_models.dart';
import 'package:cleanops_admin_web/core/network/admin_api_client.dart';
import 'package:flutter/foundation.dart';

class AdminSession extends ChangeNotifier {
  AdminSession({required this.api});

  final AdminApiClient api;

  AdminUser? _user;
  String? _accessToken;
  int _pendingApplicationsCount = 0;
  final Map<String, String> _issuedInviteCodes = {};
  final Map<String, WasteCategory> _inactiveSessionCategories = {};

  AdminUser? get user => _user;
  bool get isAuthenticated => _user != null && _accessToken != null;
  int get pendingApplicationsCount => _pendingApplicationsCount;

  String? inviteCodeForCompany(String companyId) =>
      _issuedInviteCodes[companyId];

  List<WasteCategory> mergeSessionCategories(List<WasteCategory> activeFromApi) {
    final byId = <String, WasteCategory>{
      for (final item in activeFromApi) item.id: item,
    };
    for (final entry in _inactiveSessionCategories.entries) {
      byId.putIfAbsent(entry.key, () => entry.value);
    }
    final result = byId.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  void rememberCategory(WasteCategory category) {
    if (category.active) {
      _inactiveSessionCategories.remove(category.id);
    } else {
      _inactiveSessionCategories[category.id] = category;
    }
    notifyListeners();
  }

  void rememberInviteCode(String companyId, String inviteCode) {
    if (companyId.isEmpty || inviteCode.isEmpty) return;
    _issuedInviteCodes[companyId] = inviteCode;
    notifyListeners();
  }

  void setPendingApplicationsCount(int count) {
    if (_pendingApplicationsCount == count) return;
    _pendingApplicationsCount = count;
    notifyListeners();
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
    api.setAccessToken(_accessToken);
    notifyListeners();
  }

  void updateUser(AdminUser updated) {
    _user = updated;
    notifyListeners();
  }

  void signOut() {
    _accessToken = null;
    _user = null;
    _pendingApplicationsCount = 0;
    _issuedInviteCodes.clear();
    _inactiveSessionCategories.clear();
    api.setAccessToken(null);
    notifyListeners();
  }
}
