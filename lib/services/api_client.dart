import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';
import 'auth_session_store.dart';

/// Structured API exception matching ULVENIK's sanitized backend error envelope.
class ApiException implements Exception {
  final int statusCode;
  final String errorCode;
  final String message;
  final String? developerErrorId;

  const ApiException({
    required this.statusCode,
    required this.errorCode,
    required this.message,
    this.developerErrorId,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isConflict => statusCode == 409;
  bool get isNetworkError => statusCode == 0;

  @override
  String toString() => 'ApiException($statusCode, $errorCode): $message';
}

/// Unified HTTP client for ULVENIK `/api/v1/` with automatic Bearer token
/// attachment, single-flight refresh token rotation, and envelope unwrapping.
class UlvenikApiClient {
  UlvenikApiClient({
    String? baseUrl,
    http.Client? httpClient,
    AuthSessionStore? sessionStore,
  })  : baseUrl = (baseUrl ?? ApiConfig.baseUrl).replaceAll(RegExp(r'/+$'), ''),
        _http = httpClient ?? http.Client(),
        _session = sessionStore ?? AuthSessionStore.instance;

  static final UlvenikApiClient instance = UlvenikApiClient();

  final String baseUrl;
  final http.Client _http;
  final AuthSessionStore _session;
  Future<bool>? _inflightRefresh;

  // ── Core HTTP Helpers ───────────────────────────────────────────────────

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    bool authenticated = true,
  }) =>
      _request('GET', path, query: query, authenticated: authenticated);

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _request('POST', path, body: body, authenticated: authenticated);

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _request('PATCH', path, body: body, authenticated: authenticated);

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) =>
      _request('PUT', path, body: body, authenticated: authenticated);

  Future<dynamic> delete(
    String path, {
    bool authenticated = true,
  }) =>
      _request('DELETE', path, authenticated: authenticated);

  // ── Auth Convenience Methods ────────────────────────────────────────────

  Future<Map<String, dynamic>> _authenticateWithDevice(
    String path,
    Map<String, dynamic> payload, {
    required String deviceName,
    required String appVersion,
    String? pushToken,
  }) async {
    final data = await post(
      path,
      authenticated: false,
      body: {
        ...payload,
        'deviceId': _session.deviceId,
        'deviceName': deviceName,
        'platform': _currentPlatformEnum(),
        'appVersion': appVersion,
        'pushToken': ?pushToken,
      },
    ) as Map<String, dynamic>;

    await _session.saveAuthResponse(data);
    return data;
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    String? firstName,
    String? lastName,
    String? displayName,
    String deviceName = 'ULVENIK App',
    String appVersion = '1.0.0+1',
  }) =>
      _authenticateWithDevice(
        '/auth/register',
        {
          'email': email,
          'password': password,
          'firstName': ?firstName,
          'lastName': ?lastName,
          'displayName': ?displayName,
        },
        deviceName: deviceName,
        appVersion: appVersion,
      );

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    String? totpCode,
    String? recoveryCode,
    bool trustDevice = false,
    String deviceName = 'ULVENIK App',
    String appVersion = '1.0.0+1',
  }) =>
      _authenticateWithDevice(
        '/auth/login',
        {
          'email': email,
          'password': password,
          'totpCode': ?totpCode,
          'recoveryCode': ?recoveryCode,
          'trustDevice': trustDevice,
        },
        deviceName: deviceName,
        appVersion: appVersion,
      );

  /// Exchanges a verified Firebase ID token (Google, Apple, etc.) for an
  /// authoritative ULVENIK session token pair and entitlements.
  Future<Map<String, dynamic>> signInWithFirebase({
    required String idToken,
    String? firstName,
    String? lastName,
    String? pushToken,
    String deviceName = 'ULVENIK App',
    String appVersion = '1.0.0+1',
  }) =>
      _authenticateWithDevice(
        '/auth/firebase',
        {
          'idToken': idToken,
          'firstName': ?firstName,
          'lastName': ?lastName,
        },
        deviceName: deviceName,
        appVersion: appVersion,
        pushToken: pushToken,
      );

  /// Exchanges a native Google OIDC ID token directly for an ULVENIK session.
  Future<Map<String, dynamic>> signInWithGoogle({
    required String idToken,
    String? pushToken,
    String deviceName = 'ULVENIK App',
    String appVersion = '1.0.0+1',
  }) =>
      _authenticateWithDevice(
        '/auth/google',
        {'idToken': idToken},
        deviceName: deviceName,
        appVersion: appVersion,
        pushToken: pushToken,
      );

  /// Exchanges a native Sign in with Apple JWT identity token directly.
  Future<Map<String, dynamic>> signInWithApple({
    required String identityToken,
    String? firstName,
    String? lastName,
    String? pushToken,
    String deviceName = 'ULVENIK App',
    String appVersion = '1.0.0+1',
  }) =>
      _authenticateWithDevice(
        '/auth/apple',
        {
          'identityToken': identityToken,
          'firstName': ?firstName,
          'lastName': ?lastName,
        },
        deviceName: deviceName,
        appVersion: appVersion,
        pushToken: pushToken,
      );

  Future<void> updatePushToken(String? pushToken) async {
    await patch(
      '/auth/devices/current/push-token',
      body: {'pushToken': pushToken},
    );
  }

  Future<void> logout() async {
    try {
      if (_session.isAuthenticated) {
        await post('/auth/logout');
      }
    } catch (_) {
      // Always clear local credentials even if offline
    } finally {
      await _session.clearSession();
    }
  }

  // ── Subscription & Billing Convenience Methods ──────────────────────────

  Future<Map<String, dynamic>> getSubscriptionStatus() async {
    return await get('/subscriptions/status') as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> redeemPromoCode(String code) async {
    return await post(
      '/subscriptions/redeem',
      body: {'code': code.trim().toUpperCase()},
    ) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createStripeCheckout({
    required String tier,
    String? priceId,
    String successUrl = 'https://ulvenik.com/billing/success',
    String cancelUrl = 'https://ulvenik.com/billing/cancel',
  }) async {
    return await post(
      '/subscriptions/checkout',
      body: {
        'tier': tier,
        'priceId': ?priceId,
        'successUrl': successUrl,
        'cancelUrl': cancelUrl,
      },
    ) as Map<String, dynamic>;
  }

  // ── Internal Request + Single-Flight Refresh ────────────────────────────

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool isRetryAfterRefresh = false,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath').replace(
      queryParameters: query != null && query.isNotEmpty ? query : null,
    );

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (authenticated && _session.accessToken != null)
        'Authorization': 'Bearer ${_session.accessToken}',
    };

    http.Response response;
    try {
      final encoded = body != null ? jsonEncode(body) : null;
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (encoded != null) req.body = encoded;
      final streamed = await _http.send(req).timeout(ApiConfig.requestTimeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'NETWORK_TIMEOUT',
        message: 'Connection timed out. Changes are saved locally and will sync when online.',
      );
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'NETWORK_UNAVAILABLE',
        message: 'Unable to reach ULVENIK servers. Working offline.',
      );
    }

    // Attempt one silent refresh on 401 when refresh token exists
    if (response.statusCode == 401 &&
        authenticated &&
        !isRetryAfterRefresh &&
        _session.refreshToken != null) {
      final refreshed = await _refreshTokensOnce();
      if (refreshed) {
        return _request(
          method,
          path,
          query: query,
          body: body,
          authenticated: authenticated,
          isRetryAfterRefresh: true,
        );
      }
    }

    Map<String, dynamic>? jsonBody;
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          jsonBody = decoded;
        }
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (jsonBody != null && jsonBody['success'] == true) {
        return jsonBody['data'];
      }
      return jsonBody ?? response.body;
    }

    throw ApiException(
      statusCode: response.statusCode,
      errorCode: (jsonBody?['error_code'] as String?) ?? 'HTTP_${response.statusCode}',
      message: (jsonBody?['message'] as String?) ??
          'Request failed with status ${response.statusCode}.',
      developerErrorId: jsonBody?['developer_error_id'] as String?,
    );
  }

  Future<bool> _refreshTokensOnce() {
    _inflightRefresh ??= _performRefresh().whenComplete(() {
      _inflightRefresh = null;
    });
    return _inflightRefresh!;
  }

  Future<bool> _performRefresh() async {
    final token = _session.refreshToken;
    if (token == null || token.isEmpty) return false;

    try {
      final data = await _request(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': token},
        authenticated: false,
        isRetryAfterRefresh: true,
      );
      if (data is Map<String, dynamic>) {
        await _session.saveAuthResponse(data);
        return true;
      }
      return false;
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.errorCode == 'SESSION_REVOKED') {
        await _session.clearSession();
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  String _currentPlatformEnum() {
    if (kIsWeb) return 'WEB';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'IOS',
      TargetPlatform.android => 'ANDROID',
      TargetPlatform.windows => 'WINDOWS',
      TargetPlatform.macOS => 'MACOS',
      TargetPlatform.linux => 'LINUX',
      _ => 'WEB',
    };
  }
}
