import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'api_client.dart';
import 'auth_session_store.dart';
import 'sync_engine.dart';

enum SocialAuthProvider { google, apple }

/// Unified Firebase Auth coordinator for Google Sign-In, Sign in with Apple,
/// and FCM push-token registration against ULVENIK `/api/v1/auth/firebase`.
class SocialAuthService {
  SocialAuthService._();

  static final SocialAuthService instance = SocialAuthService._();

  static const String _firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _firebaseSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: 'ulvenik');
  static const String _firebaseStorageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const String _googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const String _appleServiceId =
      String.fromEnvironment('APPLE_SERVICE_ID', defaultValue: 'com.ulvenik.app.service');
  static const String _appleRedirectUri = String.fromEnvironment(
    'APPLE_REDIRECT_URI',
    defaultValue: 'https://ulvenik.firebaseapp.com/__/auth/handler',
  );

  bool _googleInitialized = false;

  /// Ensures Firebase Core is initialized via native config files
  /// (`google-services.json` / `GoogleServiceInfo.plist`) or `--dart-define`.
  Future<bool> ensureFirebaseInitialized() async {
    if (Firebase.apps.isNotEmpty) return true;

    try {
      if (_firebaseApiKey.isNotEmpty &&
          _firebaseAppId.isNotEmpty &&
          _firebaseSenderId.isNotEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: _firebaseApiKey,
            appId: _firebaseAppId,
            messagingSenderId: _firebaseSenderId,
            projectId: _firebaseProjectId,
            storageBucket:
                _firebaseStorageBucket.isNotEmpty ? _firebaseStorageBucket : null,
          ),
        );
      } else {
        await Firebase.initializeApp();
      }
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Signs in with the requested social [provider], exchanges the resulting
  /// Firebase ID token for an ULVENIK session, and triggers background sync.
  ///
  /// Returns `true` when sign-in completed, or `false` if the user cancelled.
  /// Throws [ApiException] with an actionable message on configuration or
  /// network errors.
  Future<bool> signInWithProvider(SocialAuthProvider provider) {
    return switch (provider) {
      SocialAuthProvider.google => signInWithGoogle(),
      SocialAuthProvider.apple => signInWithApple(),
    };
  }

  Future<bool> signInWithGoogle() async {
    await _requireFirebaseReady('Google');

    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize(
        serverClientId:
            _googleServerClientId.isNotEmpty ? _googleServerClientId : null,
      );
      _googleInitialized = true;
    }

    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'GOOGLE_SIGN_IN_UNSUPPORTED',
        message: 'Google Sign-In is not supported on this platform.',
      );
    }

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return false;
      }
      throw ApiException(
        statusCode: 400,
        errorCode: 'GOOGLE_SIGN_IN_FAILED',
        message: e.description ?? 'Google Sign-In failed. Please try again.',
      );
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const ApiException(
        statusCode: 400,
        errorCode: 'GOOGLE_TOKEN_MISSING',
        message: 'Google did not return an identity token.',
      );
    }

    final userCredential = await _signInFirebaseCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    final firebaseIdToken = await userCredential.user?.getIdToken();
    if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        errorCode: 'FIREBASE_TOKEN_MISSING',
        message: 'Unable to retrieve Firebase session token.',
      );
    }

    final (firstName, lastName) = _splitName(account.displayName);
    await _exchangeFirebaseToken(
      firebaseIdToken: firebaseIdToken,
      firstName: firstName,
      lastName: lastName,
    );
    return true;
  }

  Future<bool> signInWithApple() async {
    await _requireFirebaseReady('Apple');

    final isSupportedPlatform = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.android);
    if (!isSupportedPlatform) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'APPLE_SIGN_IN_UNAVAILABLE',
        message: 'Sign in with Apple is not available on this device.',
      );
    }

    // On Android, use Firebase Auth's configured Apple OAuth provider directly
    // instead of hardcoded Services IDs that fail with invalid_client when unconfigured.
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final provider = OAuthProvider('apple.com')
          ..addScope('email')
          ..addScope('name');
        final userCredential =
            await FirebaseAuth.instance.signInWithProvider(provider);
        final firebaseIdToken = await userCredential.user?.getIdToken();
        if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
          throw const ApiException(
            statusCode: 401,
            errorCode: 'FIREBASE_TOKEN_MISSING',
            message: 'Unable to retrieve Firebase session token.',
          );
        }
        final (firstName, lastName) =
            _splitName(userCredential.user?.displayName);
        await _exchangeFirebaseToken(
          firebaseIdToken: firebaseIdToken,
          firstName: firstName,
          lastName: lastName,
        );
        return true;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'canceled' || e.code == 'web-context-canceled') {
          return false;
        }
        final msg = (e.message ?? '').toLowerCase();
        if (e.code == 'operation-not-allowed' || msg.contains('invalid_client')) {
          throw const ApiException(
            statusCode: 400,
            errorCode: 'APPLE_SIGN_IN_UNAVAILABLE',
            message:
                'Sign in with Apple on Android is not configured in Apple Developer / Firebase yet. Please use Google Sign-In or Email.',
          );
        }
        throw ApiException(
          statusCode: 400,
          errorCode: 'APPLE_SIGN_IN_FAILED',
          message: e.message ?? 'Sign in with Apple failed. Please try again.',
        );
      }
    }

    if (!await SignInWithApple.isAvailable()) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'APPLE_SIGN_IN_UNAVAILABLE',
        message: 'Sign in with Apple is not available on this device.',
      );
    }

    final rawNonce = _generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        webAuthenticationOptions: defaultTargetPlatform == TargetPlatform.android
            ? WebAuthenticationOptions(
                clientId: _appleServiceId,
                redirectUri: Uri.parse(_appleRedirectUri),
              )
            : null,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return false;
      }
      throw ApiException(
        statusCode: 400,
        errorCode: 'APPLE_SIGN_IN_FAILED',
        message: e.message.isNotEmpty
            ? e.message
            : 'Sign in with Apple failed. Please try again.',
      );
    }

    final identityToken = credential.identityToken;
    if (identityToken == null || identityToken.isEmpty) {
      throw const ApiException(
        statusCode: 400,
        errorCode: 'APPLE_TOKEN_MISSING',
        message: 'Apple did not return an identity token.',
      );
    }

    final userCredential = await _signInFirebaseCredential(
      OAuthProvider('apple.com').credential(
        idToken: identityToken,
        rawNonce: rawNonce,
      ),
    );
    final firebaseIdToken = await userCredential.user?.getIdToken();
    if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        errorCode: 'FIREBASE_TOKEN_MISSING',
        message: 'Unable to retrieve Firebase session token.',
      );
    }

    await _exchangeFirebaseToken(
      firebaseIdToken: firebaseIdToken,
      firstName: credential.givenName,
      lastName: credential.familyName,
    );
    return true;
  }

  /// Best-effort FCM push token registration for the signed-in device.
  Future<void> syncPushTokenIfReady() async {
    if (!AuthSessionStore.instance.isAuthenticated) return;
    final token = await _readPushTokenBestEffort();
    if (token == null || token.isEmpty) return;
    try {
      await UlvenikApiClient.instance.updatePushToken(token);
    } catch (_) {
      // Never block user flow if push registration is unavailable.
    }
  }

  Future<void> _requireFirebaseReady(String providerLabel) async {
    final ready = await ensureFirebaseInitialized();
    if (!ready) {
      throw ApiException(
        statusCode: 0,
        errorCode: 'FIREBASE_NOT_CONFIGURED',
        message:
            '$providerLabel Sign-In requires Firebase client config files '
            '(google-services.json / GoogleServiceInfo.plist) for project "$_firebaseProjectId".',
      );
    }
  }

  Future<UserCredential> _signInFirebaseCredential(AuthCredential credential) async {
    try {
      return await FirebaseAuth.instance.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      throw ApiException(
        statusCode: 401,
        errorCode: e.code.toUpperCase(),
        message: e.message ?? 'Firebase authentication failed.',
      );
    }
  }

  Future<void> _exchangeFirebaseToken({
    required String firebaseIdToken,
    String? firstName,
    String? lastName,
  }) async {
    final pushToken = await _readPushTokenBestEffort();
    await UlvenikApiClient.instance.signInWithFirebase(
      idToken: firebaseIdToken,
      firstName: firstName,
      lastName: lastName,
      pushToken: pushToken,
    );
    SyncEngine.instance.syncNow();
  }

  Future<String?> _readPushTokenBestEffort() async {
    if (kIsWeb) return null;
    if (!await ensureFirebaseInitialized()) return null;
    try {
      // FCM registration token required by backend firebase-admin sendEachForMulticast.
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance
          // ignore: deprecated_member_use
          .getToken()
          .timeout(const Duration(seconds: 3));
      if (token == null || token.trim().isEmpty) return null;
      return token.trim();
    } catch (_) {
      return null;
    }
  }

  (String?, String?) _splitName(String? displayName) {
    final cleaned = displayName?.trim() ?? '';
    if (cleaned.isEmpty) return (null, null);
    final parts = cleaned.split(RegExp(r'\s+'));
    final first = parts.first;
    final last = parts.length > 1 ? parts.sublist(1).join(' ') : null;
    return (first, last);
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }
}
