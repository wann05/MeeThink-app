const List<String> namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String pad(int value) => value.toString().padLeft(2, '0');

DateTime? parseDate(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

String formatTanggal(DateTime? date) {
  if (date == null) return '-';
  return '${pad(date.day)} ${namaBulan[date.month - 1]} ${date.year}';
}

String formatRupiah(num value) {
  final text = value.toStringAsFixed(
    value == value.roundToDouble() ? 0 : 3,
  );
  final parts = text.split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return parts.length > 1 ? 'Rp $whole,${parts.last}' : 'Rp $whole';
}

String formatWaktu(Object? value) {
  final date = parseDate(value);
  if (date == null) return '-';
  return '${pad(date.hour)}.${pad(date.minute)}';
}

String formatDurasi(Object? startAt, Object? endAt) {
  final start = parseDate(startAt);
  final end = parseDate(endAt);
  if (start == null || end == null) return '-';
  final diffMinutes = ((end.millisecondsSinceEpoch - start.millisecondsSinceEpoch) / 60000).round();
  if (diffMinutes <= 0) return '-';
  final hours = diffMinutes ~/ 60;
  final minutes = diffMinutes % 60;
  if (hours == 0) return '$minutes Menit';
  if (minutes == 0) return '$hours Jam';
  return '$hours Jam $minutes Menit';
}

String getGreeting(int hour) {
  if (hour < 11) return 'Selamat Pagi';
  if (hour < 15) return 'Selamat Siang';
  if (hour < 19) return 'Selamat Sore';
  return 'Selamat Malam';
}

DateTime? toWib(Object? value) {
  final parsed =
      value is DateTime ? value : DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return null;
  return parsed.toUtc().add(const Duration(hours: 7));
}

String formatTanggalWib(Object? value) {
  final date = toWib(value);
  if (date == null) return '-';
  return '${pad(date.day)} ${namaBulan[date.month - 1]} ${date.year}';
}

String formatWaktuWib(Object? value) {
  final date = toWib(value);
  if (date == null) return '-';
  return '${pad(date.hour)}.${pad(date.minute)}';
}

String formatBatasBayarWib(DateTime? expiresAt) {
  if (expiresAt == null) return '';
  return 'Bayar sebelum ${formatTanggalWib(expiresAt)} ${formatWaktuWib(expiresAt)} WIB';
}
