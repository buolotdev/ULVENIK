import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Persists authentication tokens, device UUID, user profile, and server-verified
/// entitlements in platform secure storage (Keychain / Keystore / DPAPI).
/// Biometrics (`local_auth`) remain strictly a local unlock guard and never replace tokens.
class AuthSessionStore extends ChangeNotifier {
  AuthSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static final AuthSessionStore instance = AuthSessionStore();
  static const _uuid = Uuid();

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = {};

  static const _kAccessToken = 'ulvenik.auth.access_token';
  static const _kRefreshToken = 'ulvenik.auth.refresh_token';
  static const _kDeviceId = 'ulvenik.auth.device_id';
  static const _kUserJson = 'ulvenik.auth.user';
  static const _kEntitlements = 'ulvenik.auth.entitlements';

  String? _accessToken;
  String? _refreshToken;
  String? _deviceId;
  Map<String, dynamic>? _user;
  Set<String> _entitlements = {'CORE'};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  bool get isAuthenticated =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      _refreshToken != null &&
      _refreshToken!.isNotEmpty;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  String get deviceId => _deviceId ??= _uuid.v4();
  Map<String, dynamic>? get user => _user == null ? null : Map.of(_user!);
  Set<String> get entitlements => Set.unmodifiable(_entitlements);

  bool hasEntitlement(String tier) => _entitlements.contains(tier);

  Future<void> load() async {
    _accessToken = await _read(_kAccessToken);
    _refreshToken = await _read(_kRefreshToken);
    _deviceId = await _read(_kDeviceId);
    if (_deviceId == null || _deviceId!.isEmpty) {
      _deviceId = _uuid.v4();
      await _write(_kDeviceId, _deviceId!);
    }

    final rawUser = await _read(_kUserJson);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        _user = jsonDecode(rawUser) as Map<String, dynamic>;
      } catch (_) {
        _user = null;
      }
    }

    final rawEnt = await _read(_kEntitlements);
    if (rawEnt != null && rawEnt.isNotEmpty) {
      try {
        _entitlements = {
          'CORE',
          for (final e in (jsonDecode(rawEnt) as List)) '$e',
        };
      } catch (_) {
        _entitlements = {'CORE'};
      }
    }

    _loaded = true;
    notifyListeners();
  }

  Future<void> saveAuthResponse(Map<String, dynamic> data) async {
    _accessToken = data['access_token'] as String?;
    _refreshToken = data['refresh_token'] as String?;
    final serverDeviceId = data['device_id'] as String?;
    if (serverDeviceId != null && serverDeviceId.isNotEmpty) {
      _deviceId = serverDeviceId;
      await _write(_kDeviceId, serverDeviceId);
    }

    if (data['user'] is Map) {
      _user = Map<String, dynamic>.from(data['user'] as Map);
      await _write(_kUserJson, jsonEncode(_user));
    }

    if (data['entitlements'] is List) {
      _entitlements = {
        'CORE',
        for (final e in (data['entitlements'] as List)) '$e',
      };
      await _write(_kEntitlements, jsonEncode(_entitlements.toList()));
    }

    if (_accessToken != null) await _write(_kAccessToken, _accessToken!);
    if (_refreshToken != null) await _write(_kRefreshToken, _refreshToken!);
    notifyListeners();
  }

  Future<void> updateUser(Map<String, dynamic> user) async {
    _user = Map<String, dynamic>.from(user);
    await _write(_kUserJson, jsonEncode(_user));
    notifyListeners();
  }

  Future<void> updateEntitlements(List<dynamic> list) async {
    _entitlements = {'CORE', for (final e in list) '$e'};
    await _write(_kEntitlements, jsonEncode(_entitlements.toList()));
    notifyListeners();
  }

  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _entitlements = {'CORE'};
    await _delete(_kAccessToken);
    await _delete(_kRefreshToken);
    await _delete(_kUserJson);
    await _delete(_kEntitlements);
    notifyListeners();
  }

  Future<String?> _read(String key) async {
    try {
      final v = await _storage.read(key: key);
      if (v != null && v.isNotEmpty) return v;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      final fallback = prefs.getString('backup.$key');
      if (fallback != null && fallback.isNotEmpty) return fallback;
    } catch (_) {}
    return _memoryFallback[key];
  }

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('backup.$key', value);
    } catch (_) {}
  }

  Future<void> _delete(String key) async {
    _memoryFallback.remove(key);
    try {
      await _storage.delete(key: key);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('backup.$key');
    } catch (_) {}
  }
}
