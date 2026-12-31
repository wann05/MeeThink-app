import 'package:http/http.dart' as http;

import '../models/transaksi_riwayat.dart';
import '../models/user.dart';
import 'api_config.dart';
import 'api_service.dart';

class AuthService {
  AuthService(this._api);

  final ApiService _api;

  Future<User?> get storedUser => _api.readStoredUser();

  Future<bool> get hasStoredSession async {
    final token = await _api.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  Future<User> login(String email, String password) async {
    final result = await _api.login(email.trim(), password);
    return result.user;
  }

  Future<User?> refresh() async {
    await _api.refreshOnce();
    return _api.readStoredUser();
  }

  Future<void> logout() async {
    await _api.logoutFromBackend();
    await _api.clearSessionData();
  }

  Future<User> getMe() async {
    final data = await _api.request('/auth/me');
    final raw = data['user'];
    if (raw is! Map<String, dynamic>) {
      throw ApiException('Profil tidak valid');
    }
    final user = User.fromJson(raw);
    final token = await _api.readAccessToken();
    if (token != null && token.isNotEmpty) {
      await _api.saveSession(accessToken: token, user: user);
    }
    return user;
  }

  Future<User> updateProfile({
    required String name,
    required String phone,
    List<int>? photoBytes,
    String? photoFilename,
  }) async {
    final files = <http.MultipartFile>[];
    if (photoBytes != null && photoFilename != null) {
      files.add(
        http.MultipartFile.fromBytes('foto', photoBytes, filename: photoFilename),
      );
    }
    final data = await _api.multipartRequest(
      '/auth/profile',
      method: 'PUT',
      fields: {'name': name.trim(), 'phone': phone.trim()},
      files: files,
    );
    final raw = data['user'];
    if (raw is! Map<String, dynamic>) {
      throw ApiException('Respons profil tidak valid');
    }
    final user = User.fromJson(raw);
    final token = await _api.readAccessToken();
    if (token != null && token.isNotEmpty) {
      await _api.saveSession(accessToken: token, user: user);
    }
    return user;
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _api.request(
      '/auth/change-password',
      method: 'POST',
      body: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      skipRefreshForCodes: const {'WRONG_PASSWORD'},
    );
  }

  Future<void> requestEmailChange(String newEmail) async {
    await _api.request(
      '/auth/request-email-change',
      method: 'POST',
      body: {'newEmail': newEmail.trim()},
    );
  }

  Future<User> confirmEmailChange(String otp) async {
    final response = await _api.request(
      '/auth/confirm-email-change',
      method: 'POST',
      body: {'otp': otp.trim()},
    );
    final userJson = response['user'];
    final accessToken = response['accessToken']?.toString() ?? '';
    if (userJson is! Map<String, dynamic> || accessToken.isEmpty) {
      throw ApiException('Respons konfirmasi email tidak valid');
    }
    final user = User.fromJson(userJson);
    final refreshToken = _api.lastSetCookies[ApiConfig.refreshCookieName];
    await _api.saveSession(
      accessToken: accessToken,
      user: user,
      refreshToken: refreshToken,
    );
    return user;
  }

  Future<void> deleteAccount() async {
    await _api.request('/auth/account', method: 'DELETE');
    await _api.clearSessionData();
  }

  Future<List<TransaksiRiwayat>> getMyTransaksi() async {
    final data = await _api.request('/transaksi/saya');
    final raw = data['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(TransaksiRiwayat.fromJson)
        .toList();
  }

  String get adminLoginMessage => ApiConfig.adminLoginMessage;
}
