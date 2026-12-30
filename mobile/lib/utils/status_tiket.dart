import 'format.dart';

String labelStatusTiket(Map<String, dynamic> row, {DateTime? now}) {
  final ticketStatus = (row['ticketStatus'] ?? row['status'] ?? '').toString();
  final paymentStatus = (row['paymentStatus'] ?? '').toString();
  final endAt = parseDate(row['endAt']);
  final expiresAt = parseDate(row['expiresAt']);
  final current = now ?? DateTime.now();
  final sudahLewatPakai = endAt != null && !current.isBefore(endAt);
  final pembayaranHabis = expiresAt != null && !current.isBefore(expiresAt);

  if (paymentStatus != 'berhasil') {
    if (paymentStatus == 'menunggu_pembayaran') {
      return pembayaranHabis ? 'Kadaluwarsa' : 'Pending';
    }
    if (paymentStatus == 'kadaluwarsa') return 'Kadaluwarsa';
    if (paymentStatus == 'dibatalkan') return 'Dibatalkan';
    if (paymentStatus == 'gagal') return 'Gagal';
    return sudahLewatPakai ? 'Kadaluwarsa' : 'Pending';
  }

  if (ticketStatus == 'check_in') {
    return sudahLewatPakai ? 'Selesai' : 'Check-in';
  }
  if (ticketStatus == 'selesai') return 'Selesai';
  if (ticketStatus == 'kadaluwarsa') return 'Kadaluwarsa';

  return sudahLewatPakai ? 'Kadaluwarsa' : 'Belum check-in';
}
