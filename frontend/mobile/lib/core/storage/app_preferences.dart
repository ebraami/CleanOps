import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists non-secret local UI preferences (onboarding flag & last email).
class AppPreferences {
  static const _onboardingCompletedKey = 'onboarding_completed';
  static const _lastEmailKey = 'last_login_email';

  final FlutterSecureStorage _storage;

  const AppPreferences({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  Future<void> setOnboardingCompleted() async {
    await _storage.write(key: _onboardingCompletedKey, value: 'true');
  }

  Future<bool> hasCompletedOnboarding() async {
    try {
      final value = await _storage.read(key: _onboardingCompletedKey);
      return value == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> saveLastEmail(String email) async {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return;
    try {
      await _storage.write(key: _lastEmailKey, value: trimmed);
    } catch (_) {
      // Best-effort email pre-fill only.
    }
  }

  Future<String?> getLastEmail() async {
    try {
      return await _storage.read(key: _lastEmailKey);
    } catch (_) {
      return null;
    }
  }
}
