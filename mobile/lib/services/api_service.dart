import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/user.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  final String? code;

  ApiException(this.message, {this.status, this.code});

  @override
  String toString() => message;
}

class RefreshUnavailableException implements Exception {
  final String message;

  RefreshUnavailableException(this.message);

  @override
  String toString() => message;
}

class SessionRejectedException implements Exception {
  final String message;

  const SessionRejectedException([
    this.message = 'Sesi berakhir, silakan login kembali',
  ]);

  @override
  String toString() => message;
}

class AdminNotAllowedException implements Exception {
  final String message;

  const AdminNotAllowedException([this.message = ApiConfig.adminLoginMessage]);

  @override
  String toString() => message;
}

class LoginResult {
  final User user;
  final String accessToken;
  final String? refreshToken;

  const LoginResult({
    required this.user,
    required this.accessToken,
    this.refreshToken,
  });
}

class ApiService {
  ApiService({FlutterSecureStorage? storage, http.Client? client})
      : _storage = storage ?? const FlutterSecureStorage(),
        _client = client ?? http.Client();

  static const String accessTokenKey = 'access_token';
  static const String refreshTokenKey = 'refresh_token';
  static const String userKey = 'user_json';

  final FlutterSecureStorage _storage;
  final http.Client _client;
  Future<String>? _refreshFuture;
  Map<String, String> _lastSetCookies = const {};

  void Function()? onSessionRejected;
  Map<String, String> get lastSetCookies => _lastSetCookies;

  Future<String?> readAccessToken() => _storage.read(key: accessTokenKey);

  Future<User?> readStoredUser() async {
    final raw = await _storage.read(key: userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return User.fromJson(decoded);
    } catch (_) {}
    return null;
  }

  Future<void> clearSessionData() => _storage.deleteAll();

  Future<void> saveSession({
    required String accessToken,
    required User user,
    String? refreshToken,
  }) async {
    await _storage.write(key: accessTokenKey, value: accessToken);
    await _storage.write(key: userKey, value: jsonEncode(user.toJson()));
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: refreshTokenKey, value: refreshToken);
    }
  }

  Map<String, String> parseSetCookies(http.Response response) {
    final raw = response.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return {};
    final cookies = <String, String>{};
    final pattern = RegExp(r'(?:^|,\s*)([^=,\s;]+)=([^;]*)');
    for (final match in pattern.allMatches(raw)) {
      final name = match.group(1)?.trim();
      final value = match.group(2)?.trim();
      if (name != null && value != null && value.isNotEmpty) {
        cookies[name] = value;
      }
    }
    return cookies;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String> headers = const {},
  }) async {
    final request = http.Request(method, Uri.parse('${ApiConfig.baseUrl}$path'));
    request.headers.addAll(headers);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    try {
      final streamed = await _client.send(request).timeout(ApiConfig.timeout);
      final response =
          await http.Response.fromStream(streamed).timeout(ApiConfig.timeout);
      _lastSetCookies = parseSetCookies(response);
      return response;
    } on SocketException catch (e) {
      throw RefreshUnavailableException(
        'Tidak ada koneksi internet: ${e.message}',
      );
    } on TimeoutException {
      throw RefreshUnavailableException('Koneksi terlalu lama, coba lagi');
    } on http.ClientException catch (e) {
      throw RefreshUnavailableException('Gagal terhubung ke server: ${e.message}');
    }
  }

  Map<String, dynamic>? _tryParseMap(http.Response response) {
    final body = response.body.trim();
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    final parsed = _tryParseMap(response);
    if (response.statusCode >= 400) {
      throw ApiException(
        parsed?['message']?.toString() ?? 'Terjadi kesalahan pada server',
        status: response.statusCode,
        code: parsed?['code']?.toString(),
      );
    }
    if (parsed == null) {
      throw ApiException('Respons server tidak valid', status: response.statusCode);
    }
    return parsed;
  }

  Future<Map<String, String>> _bearerHeaders() async {
    final token = await readAccessToken();
    return {
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    Set<String> skipRefreshForCodes = const {},
  }) async {
    final first = await _send(
      method,
      path,
      body: body,
      headers: await _bearerHeaders(),
    );
    if (first.statusCode != 401) return _decodeMap(first);

    final code = _tryParseMap(first)?['code']?.toString() ?? '';
    if (code.startsWith('MIDTRANS_') || skipRefreshForCodes.contains(code)) {
      return _decodeMap(first);
    }

    final token = await refreshOnce();
    final retry = await _send(
      method,
      path,
      body: body,
      headers: {'Authorization': 'Bearer $token'},
    );
    return _decodeMap(retry);
  }

  Future<Map<String, dynamic>> multipartRequest(
    String path, {
    String method = 'PUT',
    required Map<String, String> fields,
    List<http.MultipartFile> files = const [],
    Set<String> skipRefreshForCodes = const {},
  }) async {
    Future<http.Response> send(String? token) async {
      final request = http.MultipartRequest(
        method,
        Uri.parse('${ApiConfig.baseUrl}$path'),
      );
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.fields.addAll(fields);
      request.files.addAll(files);
      try {
        final streamed = await _client.send(request).timeout(ApiConfig.timeout);
        final response = await http.Response.fromStream(streamed)
            .timeout(ApiConfig.timeout);
        _lastSetCookies = parseSetCookies(response);
        return response;
      } on SocketException catch (e) {
        throw RefreshUnavailableException(
          'Tidak ada koneksi internet: ${e.message}',
        );
      } on TimeoutException {
        throw RefreshUnavailableException('Koneksi terlalu lama, coba lagi');
      } on http.ClientException catch (e) {
        throw RefreshUnavailableException('Gagal terhubung ke server: ${e.message}');
      }
    }

    final first = await send(await readAccessToken());
    if (first.statusCode != 401) return _decodeMap(first);
    final code = _tryParseMap(first)?['code']?.toString() ?? '';
    if (code.startsWith('MIDTRANS_') || skipRefreshForCodes.contains(code)) {
      return _decodeMap(first);
    }
    final token = await refreshOnce();
    final retry = await send(token);
    return _decodeMap(retry);
  }

  Future<String> refreshOnce() {
    return _refreshFuture ??= _performRefresh().whenComplete(() {
      _refreshFuture = null;
    });
  }

  Future<String> _performRefresh() async {
    final refreshToken = await _storage.read(key: refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) {
      await _rejectSession();
      throw const SessionRejectedException();
    }

    final response = await _send(
      'POST',
      '/auth/refresh',
      headers: {
        'Cookie': '${ApiConfig.refreshCookieName}=$refreshToken',
      },
    );

    if (response.statusCode == 401) {
      final message = _tryParseMap(response)?['message']?.toString() ??
          'Sesi berakhir, silakan login kembali';
      await _rejectSession();
      throw SessionRejectedException(message);
    }
    if (response.statusCode >= 500) {
      final message = _tryParseMap(response)?['message']?.toString() ??
          'Server error, coba lagi';
      throw RefreshUnavailableException(message);
    }

    final payload = _decodeMap(response);
    final accessToken = payload['accessToken']?.toString() ?? '';
    final userJson = payload['user'];
    if (accessToken.isEmpty || userJson is! Map<String, dynamic>) {
      await _rejectSession();
      throw const SessionRejectedException('Respons sesi tidak valid');
    }

    final user = User.fromJson(userJson);
    if (user.isAdmin) {
      await logoutFromBackend(accessToken: accessToken);
      await _rejectSession();
      throw const AdminNotAllowedException();
    }

    final cookies = parseSetCookies(response);
    final rotated = cookies[ApiConfig.refreshCookieName];
    final tokenToStore = (rotated != null && rotated.isNotEmpty)
        ? rotated
        : refreshToken;

    await saveSession(
      accessToken: accessToken,
      refreshToken: tokenToStore,
      user: user,
    );
    return accessToken;
  }

  Future<void> _rejectSession() async {
    await clearSessionData();
    onSessionRejected?.call();
  }

  Future<LoginResult> login(String email, String password) async {
    final response = await _send(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    final payload = _decodeMap(response);
    final accessToken = payload['accessToken']?.toString() ?? '';
    final userJson = payload['user'];
    if (accessToken.isEmpty || userJson is! Map<String, dynamic>) {
      throw ApiException(
        payload['message']?.toString() ?? 'Respons login tidak valid',
        status: response.statusCode,
      );
    }

    final user = User.fromJson(userJson);
    if (user.isAdmin) {
      await logoutFromBackend(accessToken: accessToken);
      await clearSessionData();
      throw const AdminNotAllowedException();
    }

    final cookies = parseSetCookies(response);
    final refreshToken = cookies[ApiConfig.refreshCookieName];

    await _storage.write(key: accessTokenKey, value: accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: refreshTokenKey, value: refreshToken);
    }
    await _storage.write(key: userKey, value: jsonEncode(user.toJson()));
    return LoginResult(
      user: user,
      accessToken: accessToken,
      refreshToken: (refreshToken != null && refreshToken.isNotEmpty)
          ? refreshToken
          : null,
    );
  }

  Future<LoginResult> loginWithGoogle({String? idToken, String? accessToken}) async {
    final response = await _send(
      'POST',
      '/auth/google',
      body: {
        if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
        if (accessToken != null && accessToken.isNotEmpty) 'accessToken': accessToken,
      },
    );
    final payload = _decodeMap(response);
    final token = payload['accessToken']?.toString() ?? '';
    final userJson = payload['user'];
    if (token.isEmpty || userJson is! Map<String, dynamic>) {
      throw ApiException(
        payload['message']?.toString() ?? 'Respons login tidak valid',
        status: response.statusCode,
      );
    }

    final user = User.fromJson(userJson);
    if (user.isAdmin) {
      await logoutFromBackend(accessToken: token);
      await clearSessionData();
      throw const AdminNotAllowedException();
    }

    final cookies = parseSetCookies(response);
    final refreshToken = cookies[ApiConfig.refreshCookieName];

    await _storage.write(key: accessTokenKey, value: token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: refreshTokenKey, value: refreshToken);
    }
    await _storage.write(key: userKey, value: jsonEncode(user.toJson()));
    return LoginResult(
      user: user,
      accessToken: token,
      refreshToken: (refreshToken != null && refreshToken.isNotEmpty)
          ? refreshToken
          : null,
    );
  }

  Future<void> logoutFromBackend({String? accessToken}) async {
    final token = accessToken ?? await readAccessToken();
    try {
      await _send(
        'POST',
        '/auth/logout',
        headers: {
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
    } catch (_) {}
  }
}
