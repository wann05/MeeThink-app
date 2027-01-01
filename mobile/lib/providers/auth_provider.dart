import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required ApiService apiService})
      : _api = apiService,
        _authService = AuthService(apiService) {
    _api.onSessionRejected = _handleSessionRejected;
  }

  final ApiService _api;
  final AuthService _authService;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  String? _errorMessage;
  String? _errorCode;

  AuthStatus get status => _status;
  User? get user => _user;
  String? get errorMessage => _errorMessage;
  String? get errorCode => _errorCode;
  ApiService get api => _api;

  Future<void> restoreSession() async {
    final storedUser = await _authService.storedUser;
    final hasSession = await _authService.hasStoredSession;

    if (!hasSession || storedUser == null) {
      _setUnauthenticated();
      return;
    }

    _user = storedUser;
    _status = AuthStatus.authenticated;
    notifyListeners();

    try {
      final refreshedUser = await _authService.refresh();
      if (refreshedUser != null) _user = refreshedUser;
      notifyListeners();
    } on SessionRejectedException {
      return;
    } on RefreshUnavailableException {
      return;
    } on ApiException {
      return;
    }
  }

  Future<bool> login(String email, String password) async {
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      _user = await _authService.login(email, password);
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on AdminNotAllowedException catch (e) {
      _errorMessage = e.message;
      _errorCode = 'ADMIN_NOT_ALLOWED';
      _setUnauthenticated();
      return false;
    } on RefreshUnavailableException catch (e) {
      _errorMessage = e.message;
      _errorCode = 'NETWORK_ERROR';
      notifyListeners();
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _errorCode = e.code;
      notifyListeners();
      return false;
    }
  }

  Future<bool> loginWithGoogle() async {
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();

    try {
      _user = await _authService.loginWithGoogle();
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on AdminNotAllowedException catch (e) {
      _errorMessage = e.message;
      _errorCode = 'ADMIN_NOT_ALLOWED';
      _setUnauthenticated();
      return false;
    } on RefreshUnavailableException catch (e) {
      _errorMessage = e.message;
      _errorCode = 'NETWORK_ERROR';
      notifyListeners();
      return false;
    } on GoogleSignInCancelledException {
      notifyListeners();
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _errorCode = e.code;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Login dengan Google gagal. Silakan coba lagi.';
      _errorCode = 'GOOGLE_LOGIN_FAILED';
      notifyListeners();
      return false;
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _authService.register(name: name, email: email, password: password);
  }

  Future<OtpResponse> sendOtp(String email) {
    return _authService.sendOtp(email);
  }

  Future<VerifyOtpResult> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final result = await _authService.verifyOtp(email: email, otp: otp);
    if (result.user != null &&
        result.accessToken != null &&
        result.accessToken!.isNotEmpty) {
      _user = result.user;
    }
    return result;
  }

  void activateSession() {
    if (_user == null) return;
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  Future<OtpResponse> forgotPassword(String email) {
    return _authService.forgotPassword(email);
  }

  Future<String> verifyResetOtp({required String email, required String otp}) {
    return _authService.verifyResetOtp(email: email, otp: otp);
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String password,
  }) {
    return _authService.resetPassword(email: email, otp: otp, password: password);
  }

  Future<void> logout() async {
    await _authService.logout();
    _setUnauthenticated();
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _authService.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    );
  }

  Future<void> requestEmailChange(String newEmail) async {
    await _authService.requestEmailChange(newEmail);
  }

  Future<User> confirmEmailChange(String otp) async {
    final updated = await _authService.confirmEmailChange(otp);
    _user = updated;
    if (_status != AuthStatus.unauthenticated) {
      _status = AuthStatus.authenticated;
    }
    notifyListeners();
    return updated;
  }

  Future<void> deleteAccount() async {
    await _authService.deleteAccount();
    _setUnauthenticated();
  }

  Future<void> refreshUser() async {
    try {
      final me = await _authService.getMe();
      _user = me;
      if (_status != AuthStatus.unauthenticated) {
        _status = AuthStatus.authenticated;
      }
      notifyListeners();
    } on SessionRejectedException {
      return;
    } on RefreshUnavailableException {
      return;
    } on ApiException {
      return;
    }
  }

  void setUser(User user) {
    _user = user;
    if (_status != AuthStatus.unauthenticated) {
      _status = AuthStatus.authenticated;
    }
    notifyListeners();
  }

  void clearErrorMessage() {
    if (_errorMessage == null && _errorCode == null) return;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
  }

  void _handleSessionRejected() {
    _setUnauthenticated();
  }

  void _setUnauthenticated() {
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
