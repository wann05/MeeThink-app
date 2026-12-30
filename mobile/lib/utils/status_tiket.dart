import 'format.dart';

String labelStatusTiketDariNilai({
  required String ticketStatus,
  required String paymentStatus,
  DateTime? endAt,
  DateTime? expiresAt,
  DateTime? now,
}) {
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

String labelStatusTiket(Map<String, dynamic> row, {DateTime? now}) {
  return labelStatusTiketDariNilai(
    ticketStatus: (row['ticketStatus'] ?? row['status'] ?? '').toString(),
    paymentStatus: (row['paymentStatus'] ?? '').toString(),
    endAt: parseDate(row['endAt']),
    expiresAt: parseDate(row['expiresAt']),
    now: now,
  );
}
