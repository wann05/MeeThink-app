abstract final class ApiConfig {
  static const String baseUrl = 'https://meethink-backend.vercel.app/api';
  static const Duration timeout = Duration(seconds: 15);
  static const String refreshCookieName = 'meethink_refresh';
  static const String googleServerClientId =
      '821190909815-ojqhetb7m211o42l7ekrvvb638oa8ok9.apps.googleusercontent.com';
  static const String adminLoginMessage =
      'Akun admin tidak dapat masuk di aplikasi mobile. Silakan gunakan aplikasi web.';
}
