import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'api_service.dart';

/// Authentic Google Sign-In Service
/// Directly interfaces with Android Google Play Services / iOS GIDSignIn.
class GoogleAuthService {
  static final GoogleAuthService _instance = GoogleAuthService._internal();
  factory GoogleAuthService() => _instance;
  GoogleAuthService._internal();

  // Optional iOS OAuth client ID passed via --dart-define=IOS_GOOGLE_CLIENT_ID=...
  // Without an iOS client ID, calling google_sign_in on iOS throws a fatal
  // native NSInvalidArgumentException in GIDSignIn.
  static const String _iosClientId = String.fromEnvironment(
    'IOS_GOOGLE_CLIENT_ID',
  );
  static const String _iosServerClientId = String.fromEnvironment(
    'IOS_GOOGLE_SERVER_CLIENT_ID',
  );

  // The WEB OAuth client ID (not a secret). Google signs the idToken for it and
  // the server checks the token was made for this ID.
  static const String _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static bool get isConfiguredForCurrentPlatform =>
      // Not in the browser yet: Google needs its own button there and the site's
      // address registered in Google Cloud.
      !kIsWeb && (!Platform.isIOS || _iosClientId.isNotEmpty);

  late final GoogleSignIn _googleSignIn = (!kIsWeb &&
          Platform.isIOS &&
          _iosClientId.isNotEmpty)
      ? GoogleSignIn(
          scopes: ['email', 'profile'],
          clientId: _iosClientId,
          serverClientId:
              _iosServerClientId.isNotEmpty ? _iosServerClientId : null,
        )
      : GoogleSignIn(
          scopes: ['email', 'profile'],
          serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
        );

  /// Performs authentic Google Sign-In using native Google Sign-In SDK.
  /// [createAccount] is true only on the Create Account page.
  Future<Map<String, dynamic>> signInWithGoogle({
    bool createAccount = false,
  }) async {
    if (!isConfiguredForCurrentPlatform) {
      return {
        'success': false,
        'canceled': false,
        'notConfigured': true,
        'error': 'Google Sign-In is not configured for iOS yet.',
      };
    }
    try {
      // Disconnect or sign out previous cached session to always show real account picker
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      final GoogleSignInAccount? account = await _googleSignIn.signIn();

      if (account == null) {
        // User closed or canceled the Google account picker
        return {'success': false, 'canceled': true};
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        return {
          'success': false,
          'canceled': false,
          'error': 'Google did not return a sign-in token. Please try again.',
        };
      }

      // The server checks the token with Google and returns our own login.
      final r = await ApiService().loginWithGoogle(
        idToken,
        purpose: createAccount ? 'signup' : 'login',
      );
      if (r['success'] != true) {
        try {
          await _googleSignIn.signOut();
        } catch (_) {}
        return {
          'success': false,
          'canceled': false,
          'error': r['error']?.toString() ?? 'Google sign-in failed.',
          'fromServer': true, // a message written for the user
          'noAccount': r['code'] == 'NO_ACCOUNT',
          // Deleted less than 24 hours ago: the caller asks, then sends the
          // same token again with recover.
          'deleted': r['code'] == 'ACCOUNT_DELETED',
          'recoverUntil': r['recoverUntil'],
          'idToken': idToken,
          'name': account.displayName ?? '',
          'email': account.email,
        };
      }
      return {
        'success': true,
        'user': Map<String, dynamic>.from(r['user'] as Map),
      };
    } catch (e) {
      debugPrint('Google Sign-In Native SDK error: $e');
      return {'success': false, 'canceled': false, 'error': e.toString()};
    }
  }

  /// Sign out from Google
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }
}
