abstract final class ApiConfig {
  static const String baseUrl = 'https://meethink-backend.vercel.app/api';
  static const Duration timeout = Duration(seconds: 15);
  static const String refreshCookieName = 'meethink_refresh';
  static const String adminLoginMessage =
      'Akun admin tidak dapat masuk di aplikasi mobile. Silakan gunakan aplikasi web.';
}
