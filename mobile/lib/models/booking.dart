import '../utils/format.dart';
import '../utils/status_tiket.dart';

class Booking {
  final String id;
  final String bookingId;
  final String ruangan;
  final String kursi;
  final DateTime? tanggalBooking;
  final DateTime? tanggalPenggunaan;
  final String mulai;
  final String selesai;
  final String durasi;
  final String status;
  final num total;
  final String metode;
  final String qrToken;

  const Booking({
    required this.id,
    required this.bookingId,
    required this.ruangan,
    required this.kursi,
    this.tanggalBooking,
    this.tanggalPenggunaan,
    required this.mulai,
    required this.selesai,
    required this.durasi,
    required this.status,
    required this.total,
    required this.metode,
    required this.qrToken,
  });

  factory Booking.fromApi(Map<String, dynamic> row) {
    return Booking(
      id: row['bookingCode']?.toString() ?? (row['id']?.toString() ?? ''),
      bookingId: row['id']?.toString() ?? '',
      ruangan: (row['roomName'] ?? row['jenisName'] ?? 'Ruangan').toString(),
      kursi: (row['nomorUnit'] ?? '-').toString(),
      tanggalBooking: parseDate(row['createdAt'] ?? row['startAt']),
      tanggalPenggunaan: parseDate(row['startAt']),
      mulai: formatWaktu(row['startAt']),
      selesai: formatWaktu(row['endAt']),
      durasi: formatDurasi(row['startAt'], row['endAt']),
      status: labelStatusTiket(row),
      total: num.tryParse((row['grossAmount'] ?? row['amount'] ?? 0).toString()) ?? 0,
      metode: (row['paymentChannel'] ?? row['paymentType'] ?? '-').toString(),
      qrToken: (row['qrToken'] ?? '').toString(),
    );
  }

  bool get isActive =>
      status == 'Belum check-in' || status == 'Check-in' || status == 'Pending';

  bool get canShowQr =>
      (status == 'Belum check-in' || status == 'Check-in') && qrToken.isNotEmpty;
}
