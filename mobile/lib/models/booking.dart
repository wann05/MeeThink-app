import '../utils/format.dart';
import '../utils/status_tiket.dart';
import 'ruangan.dart';

String labelMetodePembayaran(String? channel, String? paymentType) {
  const labels = <String, String>{
    'bca': 'BCA Virtual Account',
    'bri': 'BRI Virtual Account',
    'bni': 'BNI Virtual Account',
    'mandiri': 'Mandiri Virtual Account',
    'qris': 'QRIS',
    'gopay': 'GoPay',
    'shopeepay': 'ShopeePay',
    'dana': 'DANA',
    'bank_transfer': 'Virtual Account',
  };
  final normalizedChannel = channel?.trim().toLowerCase() ?? '';
  if (normalizedChannel.isNotEmpty && labels.containsKey(normalizedChannel)) {
    return labels[normalizedChannel]!;
  }
  final fallbackType = paymentType?.trim() ?? '';
  return fallbackType.isNotEmpty ? fallbackType : '-';
}

class Booking {
  static const List<String> historyStatuses = [
    'Selesai',
    'Kadaluwarsa',
    'Gagal',
    'Dibatalkan',
  ];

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
  final String? ruanganId;
  final String jenisName;
  final DateTime? startAt;
  final DateTime? endAt;
  final DateTime? issuedAt;
  final String? paymentStatus;
  final String? paymentChannel;
  final String? paymentType;
  final num? grossAmount;
  final String? midtransOrderId;
  final String? transactionCode;
  final DateTime? expiresAt;
  final String rawTicketStatus;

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
    this.ruanganId,
    this.jenisName = '',
    this.startAt,
    this.endAt,
    this.issuedAt,
    this.paymentStatus,
    this.paymentChannel,
    this.paymentType,
    this.grossAmount,
    this.midtransOrderId,
    this.transactionCode,
    this.expiresAt,
    this.rawTicketStatus = '',
  });

  factory Booking.fromApi(Map<String, dynamic> row, {DateTime? now}) {
    final roomMap =
        row['room'] is Map<String, dynamic> ? row['room'] as Map<String, dynamic> : null;
    final roomName = _firstNonEmpty([
      row['roomName']?.toString(),
      roomMap?['name']?.toString(),
      row['jenisName']?.toString(),
      roomMap?['jenis_name']?.toString(),
    ]);
    final jenisName = _firstNonEmpty([
      row['jenisName']?.toString(),
      roomMap?['jenis_name']?.toString(),
    ]);
    final startAt = parseDate(row['startAt']);
    final endAt = parseDate(row['endAt']);
    final issuedAt = parseDate(row['issuedAt']);
    final createdAt = parseDate(row['createdAt']);
    final expiresAt = parseDate(row['expiresAt']);
    final rawGross = row['grossAmount'] ?? row['amount'];
    final parsedGross = rawGross != null ? num.tryParse(rawGross.toString()) : null;
    final paymentStatus = _nullableString(row['paymentStatus']);
    final paymentChannel = _nullableString(row['paymentChannel']);
    final paymentType = _nullableString(row['paymentType']);
    final midtransOrderId = _nullableString(row['midtransOrderId']);
    final transactionCode = _nullableString(row['transactionCode']);
    final ruanganId = _nullableString(row['ruanganId']);

    return Booking(
      id: row['bookingCode']?.toString() ?? (row['id']?.toString() ?? ''),
      bookingId: row['id']?.toString() ?? '',
      ruangan: roomName.isNotEmpty ? roomName : 'Ruangan',
      kursi: (row['nomorUnit'] ?? '-').toString(),
      tanggalBooking: createdAt ?? startAt,
      tanggalPenggunaan: startAt,
      mulai: formatWaktu(row['startAt']),
      selesai: formatWaktu(row['endAt']),
      durasi: formatDurasi(row['startAt'], row['endAt']),
      status: labelStatusTiket(row, now: now),
      total: parsedGross ?? 0,
      metode: paymentChannel ?? paymentType ?? '-',
      qrToken: (row['qrToken'] ?? '').toString(),
      ruanganId: ruanganId,
      jenisName: jenisName,
      startAt: startAt,
      endAt: endAt,
      issuedAt: issuedAt ?? createdAt,
      paymentStatus: paymentStatus,
      paymentChannel: paymentChannel,
      paymentType: paymentType,
      grossAmount: parsedGross,
      midtransOrderId: midtransOrderId,
      transactionCode: transactionCode,
      expiresAt: expiresAt,
      rawTicketStatus: (row['ticketStatus'] ?? row['status'] ?? '').toString(),
    );
  }

  static String? _nullableString(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static String _firstNonEmpty(List<String?> candidates) {
    for (final candidate in candidates) {
      final trimmed = candidate?.trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return '';
  }

  bool get isActive =>
      status == 'Belum check-in' || status == 'Check-in' || status == 'Pending';

  bool get canShowQr =>
      (status == 'Belum check-in' || status == 'Check-in') && qrToken.isNotEmpty;

  String effectiveStatusAt(DateTime now) {
    if (startAt == null &&
        endAt == null &&
        expiresAt == null &&
        paymentStatus == null &&
        rawTicketStatus.isEmpty) {
      return status;
    }
    return labelStatusTiketDariNilai(
      ticketStatus: rawTicketStatus,
      paymentStatus: paymentStatus ?? '',
      endAt: endAt,
      expiresAt: expiresAt,
      now: now,
    );
  }

  bool isActiveAt(DateTime now) {
    final currentStatus = effectiveStatusAt(now);
    return currentStatus == 'Belum check-in' ||
        currentStatus == 'Check-in' ||
        currentStatus == 'Pending';
  }

  bool isHistoryAt(DateTime now) =>
      historyStatuses.contains(effectiveStatusAt(now));

  bool isPendingAt(DateTime now) => effectiveStatusAt(now) == 'Pending';

  bool canShowQrAt(DateTime now) {
    final currentStatus = effectiveStatusAt(now);
    return paymentStatus == 'berhasil' &&
        qrToken.isNotEmpty &&
        (currentStatus == 'Belum check-in' || currentStatus == 'Check-in');
  }
}

class TicketDetail {
  const TicketDetail({
    required this.booking,
    this.room,
    this.durationHours = 0,
  });

  final Booking booking;
  final Ruangan? room;
  final int durationHours;

  factory TicketDetail.fromApi(Map<String, dynamic> row, {DateTime? now}) {
    final booking = Booking.fromApi(row, now: now);
    final room = row['room'] is Map<String, dynamic>
        ? Ruangan.fromApi(row['room'] as Map<String, dynamic>)
        : null;
    final startAt = booking.startAt;
    final endAt = booking.endAt;
    final durationHours = (startAt != null && endAt != null)
        ? ((endAt.millisecondsSinceEpoch - startAt.millisecondsSinceEpoch) /
                3600000)
            .round()
        : 0;

    return TicketDetail(
      booking: booking,
      room: room,
      durationHours: durationHours > 0 ? durationHours : 0,
    );
  }

  String get orderIdLabel {
    if (booking.midtransOrderId?.isNotEmpty == true) {
      return booking.midtransOrderId!;
    }
    if (booking.transactionCode?.isNotEmpty == true) {
      return booking.transactionCode!;
    }
    return '-';
  }

  String get jenisRuangan {
    if (room != null && room!.jenisName.isNotEmpty) return room!.jenisName;
    if (booking.jenisName.isNotEmpty) return booking.jenisName;
    return '-';
  }

  int get pricePerHour => room?.harga ?? 0;

  int get capacityMax => room?.kapasitasMax ?? 0;

  int get subtotalAmount {
    if (booking.grossAmount != null) return booking.grossAmount!.round();
    if (pricePerHour > 0 && durationHours > 0) {
      return pricePerHour * durationHours;
    }
    return 0;
  }

  String get paymentMethodLabel =>
      labelMetodePembayaran(booking.paymentChannel, booking.paymentType);

  bool canShowQrAt(DateTime now) => booking.canShowQrAt(now);

  bool showQrFailedImageAt(DateTime now) {
    final st = booking.effectiveStatusAt(now);
    return st == 'Selesai' || st == 'Kadaluwarsa' || st == 'Pending';
  }

  String qrDescriptionAt(DateTime now) {
    if (canShowQrAt(now)) {
      return 'Tunjukkan QR Code ini kepada kasir saat melakukan check-in untuk memverifikasi tiketmu';
    }
    final st = booking.effectiveStatusAt(now);
    if (st == 'Selesai') {
      return 'Tiket ini sudah selesai digunakan, sehingga QR tidak dapat dipakai lagi untuk check-in.';
    }
    if (st == 'Kadaluwarsa') {
      return 'Tiket ini sudah kadaluwarsa dan tidak dapat digunakan lagi.';
    }
    if (st == 'Pending') {
      return 'QR check-in akan tersedia setelah pembayaran berhasil.';
    }
    if (booking.paymentStatus == 'berhasil') {
      return 'QR tidak dapat digunakan karena masa pemakaian tiket sudah habis.';
    }
    return 'QR check-in akan tersedia setelah pembayaran berhasil.';
  }

  Ruangan toRuanganFallback() {
    if (room != null) return room!;
    return Ruangan(
      id: booking.ruanganId ?? '',
      nama: booking.ruangan,
      caption: '',
      deskripsi: '',
      categoryId: '',
      categoryName: '',
      jenisId: '',
      jenisName: booking.jenisName,
      kapasitasMin: 0,
      kapasitasMax: 0,
      harga: 0,
      status: 'tersedia',
      photos: const [],
      fasilitas: const [],
      fasilitasDetail: const [],
      aturanPenggunaan: const [],
    );
  }
}
