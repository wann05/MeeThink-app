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

  String get adminLoginMessage => ApiConfig.adminLoginMessage;
}
