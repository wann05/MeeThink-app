import '../utils/format.dart';

class MenuItem {
  const MenuItem({
    required this.id,
    required this.nama,
    required this.kategori,
    required this.harga,
    required this.foto,
    required this.status,
  });

  final String id;
  final String nama;
  final String kategori; // 'Makanan' | 'Minuman'
  final int harga;
  final String foto;
  final String status; // 'tersedia' | 'habis'

  bool get isAvailable => status == 'tersedia';

  factory MenuItem.fromApi(Map<String, dynamic> json) {
    final rawCategory =
        (json['category'] ?? json['kategori'] ?? '').toString().trim().toLowerCase();
    final kategori = rawCategory == 'minuman' ? 'Minuman' : 'Makanan';
    final rawStatus =
        (json['status'] ?? 'tersedia').toString().trim().toLowerCase();
    final rawPrice = json['price'] ?? json['harga'] ?? 0;

    return MenuItem(
      id: json['id']?.toString().trim() ?? '',
      nama: (json['name'] ?? json['nama'] ?? '-').toString().trim(),
      kategori: kategori,
      harga: num.tryParse(rawPrice.toString())?.round() ?? 0,
      foto: (json['photo_url'] ?? json['foto'] ?? '').toString().trim(),
      status: rawStatus.isEmpty ? 'tersedia' : rawStatus,
    );
  }
}

class MeeFoodTicket {
  const MeeFoodTicket({
    required this.id,
    required this.bookingCode,
    required this.room,
    required this.desk,
    required this.status,
    required this.ticketStatus,
    required this.paymentStatus,
    required this.startAt,
    required this.endAt,
    required this.qrToken,
  });

  final String id;
  final String bookingCode;
  final String room;
  final String desk;
  final String status; // 'Check-in' | 'Belum check-in'
  final String ticketStatus; // 'check_in' | 'belum_check_in'
  final String paymentStatus;
  final DateTime? startAt;
  final DateTime? endAt;
  final String qrToken;

  String get tanggalLabel => formatTanggal(startAt);

  static bool isTiketAktif(Map<String, dynamic> row, {DateTime? now}) {
    final rawTicketStatus =
        (row['ticketStatus'] ?? row['status'] ?? '').toString().trim();
    if (rawTicketStatus != 'check_in' && rawTicketStatus != 'belum_check_in') {
      return false;
    }
    final paymentStatus = (row['paymentStatus'] ?? '').toString().trim();
    if (paymentStatus != 'berhasil') return false;

    final current = now ?? DateTime.now();
    final endAt = parseDate(row['endAt']);
    return endAt == null || current.isBefore(endAt);
  }

  factory MeeFoodTicket.fromApi(Map<String, dynamic> row) {
    final rawTicketStatus =
        (row['ticketStatus'] ?? row['status'] ?? '').toString().trim();
    final room = (row['roomName'] ?? row['jenisName'] ?? 'Ruangan').toString().trim();
    final desk = (row['nomorUnit'] ?? '-').toString().trim();

    return MeeFoodTicket(
      id: row['id']?.toString().trim() ?? '',
      bookingCode: row['bookingCode']?.toString().trim() ?? '',
      room: room.isEmpty ? 'Ruangan' : room,
      desk: desk.isEmpty ? '-' : desk,
      status: rawTicketStatus == 'check_in' ? 'Check-in' : 'Belum check-in',
      ticketStatus: rawTicketStatus,
      paymentStatus: (row['paymentStatus'] ?? '').toString().trim(),
      startAt: parseDate(row['startAt']),
      endAt: parseDate(row['endAt']),
      qrToken: (row['qrToken'] ?? '').toString().trim(),
    );
  }
}

class MeeFoodOrderItem {
  const MeeFoodOrderItem({
    required this.menuId,
    required this.nama,
    required this.jumlah,
    required this.harga,
  });

  final String menuId;
  final String nama;
  final int jumlah;
  final int harga;

  int get subtotal => harga * jumlah;

  factory MeeFoodOrderItem.fromApi(Map<String, dynamic> json) {
    return MeeFoodOrderItem(
      menuId: json['menuId']?.toString().trim() ?? '',
      nama: (json['nama'] ?? json['name'] ?? '-').toString().trim(),
      jumlah: int.tryParse(json['jumlah']?.toString() ?? '') ?? 0,
      harga: num.tryParse(json['harga']?.toString() ?? '')?.round() ?? 0,
    );
  }
}

String statusPesananMeeFoodDariApi(String? paymentStatus, [String? rawStatus]) {
  final normalizedPayment = paymentStatus?.trim();
  if (normalizedPayment != null && normalizedPayment.isNotEmpty) {
    return switch (normalizedPayment) {
      'berhasil' => 'Selesai',
      'menunggu_pembayaran' => 'Menunggu Pembayaran',
      'kadaluwarsa' => 'Kadaluwarsa',
      'dibatalkan' => 'Dibatalkan',
      'gagal' => 'Gagal',
      _ => 'Gagal',
    };
  }
  final fallback = rawStatus?.trim() ?? '';
  if (fallback == 'Kedaluwarsa') return 'Kadaluwarsa';
  return fallback.isNotEmpty ? fallback : 'Menunggu Pembayaran';
}

class MeeFoodOrder {
  const MeeFoodOrder({
    required this.id,
    required this.pesananId,
    required this.transaksiId,
    required this.bookingId,
    required this.transactionCode,
    required this.midtransOrderId,
    required this.createdAt,
    required this.namaPemesan,
    required this.meja,
    required this.items,
    required this.total,
    required this.metodePembayaran,
    required this.paymentStatus,
    required this.status,
    required this.qrUrl,
    required this.qrString,
    required this.deeplink,
    required this.redirectUrl,
    required this.expiresAt,
  });

  final String id;
  final String? pesananId;
  final String? transaksiId;
  final String? bookingId;
  final String transactionCode;
  final String? midtransOrderId;
  final DateTime? createdAt;
  final String namaPemesan;
  final String meja;
  final List<MeeFoodOrderItem> items;
  final int total;
  final String metodePembayaran;
  final String? paymentStatus;
  final String status;
  final String qrUrl;
  final String qrString;
  final String deeplink;
  final String redirectUrl;
  final DateTime? expiresAt;

  bool get isQris => metodePembayaran.trim().toUpperCase() == 'QRIS';
  bool get isPaid => paymentStatus == 'berhasil' || status == 'Selesai';

  bool isExpiredAt(DateTime now) {
    if (isPaid) return false;
    if (paymentStatus == 'kadaluwarsa' || status == 'Kadaluwarsa') return true;
    if (isQris && expiresAt != null && !now.isBefore(expiresAt!)) return true;
    return false;
  }

  String effectiveStatusAt(DateTime now) {
    if (paymentStatus == 'menunggu_pembayaran' &&
        isQris &&
        expiresAt != null &&
        !now.isBefore(expiresAt!)) {
      return 'Kadaluwarsa';
    }
    return status;
  }

  bool canPayQrisAt(DateTime now) =>
      isQris && paymentStatus == 'menunggu_pembayaran' && !isExpiredAt(now);

  MeeFoodOrder copyWithPayment({
    String? paymentStatus,
    DateTime? expiresAt,
    int? total,
  }) {
    final nextPaymentStatus = paymentStatus ?? this.paymentStatus;
    return MeeFoodOrder(
      id: id,
      pesananId: pesananId,
      transaksiId: transaksiId,
      bookingId: bookingId,
      transactionCode: transactionCode,
      midtransOrderId: midtransOrderId,
      createdAt: createdAt,
      namaPemesan: namaPemesan,
      meja: meja,
      items: items,
      total: total ?? this.total,
      metodePembayaran: metodePembayaran,
      paymentStatus: nextPaymentStatus,
      status: statusPesananMeeFoodDariApi(nextPaymentStatus, status),
      qrUrl: qrUrl,
      qrString: qrString,
      deeplink: deeplink,
      redirectUrl: redirectUrl,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  factory MeeFoodOrder.fromApi(Map<String, dynamic> row) {
    final paymentStatus = row['paymentStatus']?.toString().trim();
    final rawStatus = row['status']?.toString().trim();
    final rawItems = row['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map<String, dynamic>>()
            .map(MeeFoodOrderItem.fromApi)
            .toList(growable: false)
        : const <MeeFoodOrderItem>[];
    final midtransId = row['midtransOrderId']?.toString().trim();
    final pesananId = row['pesananId']?.toString().trim();
    final transaksiId = row['transaksiId']?.toString().trim();
    final bookingId = row['bookingId']?.toString().trim();

    return MeeFoodOrder(
      id: (row['id'] ?? '-').toString().trim(),
      pesananId: (pesananId != null && pesananId.isNotEmpty) ? pesananId : null,
      transaksiId:
          (transaksiId != null && transaksiId.isNotEmpty) ? transaksiId : null,
      bookingId: (bookingId != null && bookingId.isNotEmpty) ? bookingId : null,
      transactionCode: (row['transactionCode'] ?? '').toString().trim(),
      midtransOrderId:
          (midtransId != null && midtransId.isNotEmpty) ? midtransId : null,
      createdAt: parseDate(row['createdAt']),
      namaPemesan: (row['namaPemesan'] ?? '-').toString().trim(),
      meja: (row['meja'] ?? '-').toString().trim(),
      items: items,
      total: num.tryParse(row['total']?.toString() ?? '')?.round() ?? 0,
      metodePembayaran: (row['metodePembayaran'] ?? '-').toString().trim(),
      paymentStatus:
          (paymentStatus != null && paymentStatus.isNotEmpty) ? paymentStatus : null,
      status: statusPesananMeeFoodDariApi(paymentStatus, rawStatus),
      qrUrl: (row['qrUrl'] ?? '').toString().trim(),
      qrString: (row['qrString'] ?? '').toString().trim(),
      deeplink: (row['deeplink'] ?? '').toString().trim(),
      redirectUrl: (row['redirectUrl'] ?? '').toString().trim(),
      expiresAt: parseDate(row['expiresAt']),
    );
  }
}
