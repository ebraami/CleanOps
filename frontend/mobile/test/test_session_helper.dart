import 'package:clean_ops/core/di/service_locator.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/storage/token_storage.dart';

class InMemoryTestTokenStorage implements TokenStorage {
  InMemoryTestTokenStorage([this._token = 'test-access-token']);

  String? _token;

  @override
  Future<void> saveAccessToken(String token) async => _token = token;

  @override
  Future<String?> getAccessToken() async => _token;

  @override
  Future<void> deleteAccessToken() async => _token = null;
}

/// Installs an authenticated test token in GetIt so tests exercising
/// `AppRouter.router` directly satisfy the `#169` route guard.
Future<void> Function() installTestSessionToken() {
  final hadToken = getIt.isRegistered<TokenStorage>();
  final previousToken = hadToken ? getIt<TokenStorage>() : null;
  if (hadToken) {
    getIt.unregister<TokenStorage>();
  }
  getIt.registerSingleton<TokenStorage>(InMemoryTestTokenStorage());
  AppRouter.setActiveSessionUser(null);
  AppRouter.setCachedHasToken(true);

  return () async {
    AppRouter.setActiveSessionUser(null);
    AppRouter.setCachedHasToken(null);
    if (getIt.isRegistered<TokenStorage>()) {
      await getIt.unregister<TokenStorage>();
    }
    if (previousToken != null) {
      getIt.registerSingleton<TokenStorage>(previousToken);
    }
  };
}
