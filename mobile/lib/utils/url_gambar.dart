import '../services/api_config.dart';

String? ambilFileIdDrive(String? url) {
  final value = url?.trim() ?? '';
  if (value.isEmpty) return null;

  final patterns = [
    RegExp(r'drive\.google\.com/thumbnail\?id=([^&]+)'),
    RegExp(r'drive\.google\.com/file/d/([^/?#]+)'),
    RegExp(r'googleusercontent\.com/d/([^/=?#]+)'),
    RegExp(r'/gambar/([A-Za-z0-9_-]{10,128})(?:[/?#]|$)'),
  ];

  for (final pattern in patterns) {
    final match = pattern.firstMatch(value);
    final id = match?.group(1)?.trim();
    if (id != null && id.isNotEmpty) return id;
  }
  return null;
}

String urlGambarDrive(String? url) {
  final raw = url?.trim() ?? '';
  if (raw.isEmpty) return '';
  final fileId = ambilFileIdDrive(raw);
  return fileId != null ? '${ApiConfig.baseUrl}/gambar/$fileId' : raw;
}

String urlGambarLangsungDrive(String? url) {
  final raw = url?.trim() ?? '';
  if (raw.isEmpty) return '';
  final fileId = ambilFileIdDrive(raw);
  return fileId != null ? 'https://lh3.googleusercontent.com/d/$fileId=w1600' : raw;
}
