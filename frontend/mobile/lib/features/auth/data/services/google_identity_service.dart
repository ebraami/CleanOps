import 'package:clean_ops/core/network/api_endpoints.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleIdentityException implements Exception {
  final String message;

  const GoogleIdentityException(this.message);

  @override
  String toString() => message;
}

abstract class GoogleIdentityService {
  Future<String?> authenticateAndGetIdToken();
  Future<void> signOut();
}

class GoogleSignInIdentityService implements GoogleIdentityService {
  final GoogleSignIn _googleSignIn;
  final String _serverClientId;
  Future<void>? _initialization;

  GoogleSignInIdentityService({
    GoogleSignIn? googleSignIn,
    String? serverClientId,
  }) : _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
       _serverClientId = serverClientId ?? ApiEndpoint.googleServerClientId;

  Future<void> _ensureInitialized() async {
    _initialization ??= _googleSignIn.initialize(
      serverClientId: _serverClientId,
    );
    try {
      await _initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  @override
  Future<String?> authenticateAndGetIdToken() async {
    try {
      await _ensureInitialized();

      if (!_googleSignIn.supportsAuthenticate()) {
        throw const GoogleIdentityException(
          'Google Sign-In is unavailable on this platform. Please sign in with email and password.',
        );
      }

      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;

      if (idToken == null || idToken.trim().isEmpty) {
        throw const GoogleIdentityException(
          'Google did not return an ID token. Please try again.',
        );
      }

      return idToken;
    } on GoogleSignInException catch (error) {
      final mapped = exceptionForGoogleSignIn(error);
      if (mapped == null) {
        return null;
      }

      throw mapped;
    } on GoogleIdentityException {
      rethrow;
    } catch (_) {
      throw const GoogleIdentityException(
        'Could not complete Google Sign-In. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureInitialized();
      await _googleSignIn.signOut();
    } catch (_) {
      // Safe no-op when Google Play Services or plugin channels are inactive.
    }
  }

  /// Maps a platform [GoogleSignInException] to a user-visible
  /// [GoogleIdentityException], or returns `null` when it appears to be an
  /// intentional user dismissal.
  static GoogleIdentityException? exceptionForGoogleSignIn(
    GoogleSignInException error,
  ) {
    if (error.code == GoogleSignInExceptionCode.canceled &&
        _isUserCancellation(error)) {
      return null;
    }

    return GoogleIdentityException(_mapGoogleSignInError(error));
  }

  static bool _isUserCancellation(GoogleSignInException error) {
    final desc = error.description?.toLowerCase().trim() ?? '';
    final details = error.details?.toString().toLowerCase().trim() ?? '';
    final combined = '$desc $details'.trim();
    if (combined.isEmpty) return true;
    const configHints = [
      '28444',
      '[10]',
      '[16]',
      'apiexception',
      'developer',
      'config',
      'credential',
      'sha',
      'caller',
      'provider',
      'package',
      'reauth',
      'no credential',
    ];
    return !configHints.any(combined.contains);
  }

  static String _mapGoogleSignInError(GoogleSignInException error) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Google Sign-In could not verify this app (${error.description ?? 'configuration error'}).';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google Sign-In was interrupted. Please try again.';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        final desc = error.description?.trim();
        if (desc != null && desc.isNotEmpty) {
          return 'Google Sign-In is not configured for this build ($desc).';
        }
        return 'Google Sign-In is not configured for this build yet.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google Sign-In could not open its sign-in sheet.';
      case GoogleSignInExceptionCode.userMismatch:
      case GoogleSignInExceptionCode.unknownError:
        return error.description ?? 'Google Sign-In failed. Please try again.';
    }
  }
}
