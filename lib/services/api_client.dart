import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// The server address, set at build time:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000
/// Empty means the app runs on its demo stand-ins, fully offline.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// An error from the server. [message] is plain language, ready to show.
class ApiException implements Exception {
  const ApiException(this.code, this.message, {this.status = 0});
  final String code;
  final String message;
  final int status;

  static const offline = ApiException(
    'OFFLINE',
    "Can't reach Cyber Potter right now. Check your internet connection and try again.",
  );

  @override
  String toString() => message;
}

/// Where sign-in tokens are kept. The refresh token is a secret, so on the
/// phone it lives in the Android Keystore / iOS Keychain, never in plain
/// shared preferences.
abstract class TokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore();
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) =>
      value == null ? _storage.delete(key: key) : _storage.write(key: key, value: value);
}

class MemoryTokenStore implements TokenStore {
  final _values = <String, String>{};
  @override
  Future<String?> read(String key) async => _values[key];
  @override
  Future<void> write(String key, String? value) async =>
      value == null ? _values.remove(key) : _values[key] = value;
}

/// Small JSON client for the Cyber Potter API (/v1).
///
/// Adds the access token, and when it has expired (after 15 minutes) swaps the
/// refresh token for new ones once and retries. Refreshes are serialised: the
/// server signs a device out if an old refresh token is used twice.
class ApiClient {
  ApiClient(this.baseUrl, {http.Client? httpClient, TokenStore? tokens})
      : _http = httpClient ?? http.Client(),
        tokens = tokens ?? const SecureTokenStore();

  final String baseUrl;
  final http.Client _http;
  final TokenStore tokens;
  Future<bool>? _refreshing;

  static const _access = 'cp.accessToken';
  static const _refresh = 'cp.refreshToken';
  static const _device = 'cp.deviceId';

  Future<bool> get hasSession async => (await tokens.read(_refresh)) != null;

  Future<void> saveTokens(Map<String, dynamic> body) async {
    await tokens.write(_access, body['accessToken'] as String?);
    await tokens.write(_refresh, body['refreshToken'] as String?);
  }

  Future<void> clearTokens() async {
    await tokens.write(_access, null);
    await tokens.write(_refresh, null);
  }

  Future<String?> get deviceId => tokens.read(_device);
  Future<void> setDeviceId(String id) => tokens.write(_device, id);

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<Map<String, dynamic>> post(String path, [Object? body]) => _send('POST', path, body: body);
  Future<Map<String, dynamic>> patch(String path, Object body) => _send('PATCH', path, body: body);
  Future<Map<String, dynamic>> put(String path, Object body) => _send('PUT', path, body: body);
  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool retried = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final token = await tokens.read(_access);
    final request = http.Request(method, uri)
      ..headers['accept'] = 'application/json'
      ..headers['content-type'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(request).timeout(const Duration(seconds: 15)));
    } on TimeoutException {
      throw ApiException.offline;
    } on http.ClientException {
      throw ApiException.offline;
    }

    if (res.statusCode == 401 && token != null && !retried && path != '/v1/auth/refresh') {
      if (await _refreshTokens()) return _send(method, path, body: body, query: query, retried: true);
    }

    final json = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return json is Map<String, dynamic> ? json : <String, dynamic>{'data': json};
    }
    final error = (json is Map<String, dynamic> ? json['error'] : null) as Map<String, dynamic>?;
    throw ApiException(
      error?['code'] as String? ?? 'HTTP_${res.statusCode}',
      error?['message'] as String? ?? 'Something went wrong. Please try again.',
      status: res.statusCode,
    );
  }

  Future<bool> _refreshTokens() {
    return _refreshing ??= () async {
      try {
        final refresh = await tokens.read(_refresh);
        if (refresh == null) return false;
        final body = await _send('POST', '/v1/auth/refresh', body: {'refreshToken': refresh}, retried: true);
        await saveTokens(body);
        return true;
      } on ApiException catch (e) {
        if (e.status == 401) await clearTokens();
        return false;
      } finally {
        _refreshing = null;
      }
    }();
  }
}
