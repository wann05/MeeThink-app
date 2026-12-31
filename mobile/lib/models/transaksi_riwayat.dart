class TransaksiRiwayat {
  final String id;
  final DateTime? tanggal;
  final String jenis;
  final String metode;
  final String status;
  final int total;
  final String kodeSumber;
  final TransaksiBooking? booking;
  final TransaksiPesanan? pesanan;

  const TransaksiRiwayat({
    required this.id,
    this.tanggal,
    required this.jenis,
    required this.metode,
    required this.status,
    required this.total,
    required this.kodeSumber,
    this.booking,
    this.pesanan,
  });

  factory TransaksiRiwayat.fromJson(Map<String, dynamic> json) {
    return TransaksiRiwayat(
      id: json['id']?.toString() ?? '',
      tanggal: DateTime.tryParse(json['tanggal']?.toString() ?? ''),
      jenis: json['jenis']?.toString() ?? '',
      metode: json['metode']?.toString() ?? '-',
      status: json['status']?.toString() ?? '',
      total: (json['total'] as num?)?.toInt() ?? 0,
      kodeSumber: json['kodeSumber']?.toString() ?? '',
      booking: json['booking'] is Map<String, dynamic>
          ? TransaksiBooking.fromJson(json['booking'] as Map<String, dynamic>)
          : null,
      pesanan: json['pesanan'] is Map<String, dynamic>
          ? TransaksiPesanan.fromJson(json['pesanan'] as Map<String, dynamic>)
          : null,
    );
  }

  bool get isTiket => jenis.toLowerCase().contains('booking');
  bool get isMeeFood => jenis.toLowerCase().contains('mee');
}

class TransaksiBooking {
  final String kode;
  final String ruangan;
  final String tanggalPenggunaan;
  final String mulai;
  final String selesai;
  final String durasi;

  const TransaksiBooking({
    required this.kode,
    required this.ruangan,
    required this.tanggalPenggunaan,
    required this.mulai,
    required this.selesai,
    required this.durasi,
  });

  factory TransaksiBooking.fromJson(Map<String, dynamic> json) {
    return TransaksiBooking(
      kode: json['kode']?.toString() ?? '',
      ruangan: json['ruangan']?.toString() ?? '-',
      tanggalPenggunaan: json['tanggalPenggunaan']?.toString() ?? '-',
      mulai: json['mulai']?.toString() ?? '-',
      selesai: json['selesai']?.toString() ?? '-',
      durasi: json['durasi']?.toString() ?? '-',
    );
  }
}

class TransaksiPesanan {
  final String kode;
  final String meja;
  final List<TransaksiItem> items;

  const TransaksiPesanan({
    required this.kode,
    required this.meja,
    required this.items,
  });

  factory TransaksiPesanan.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return TransaksiPesanan(
      kode: json['kode']?.toString() ?? '',
      meja: json['meja']?.toString() ?? '-',
      items: rawItems is List
          ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(TransaksiItem.fromJson)
              .toList()
          : const [],
    );
  }
}

class TransaksiItem {
  final String nama;
  final int jumlah;
  final int harga;

  const TransaksiItem({required this.nama, required this.jumlah, required this.harga});

  factory TransaksiItem.fromJson(Map<String, dynamic> json) {
    return TransaksiItem(
      nama: json['nama']?.toString() ?? '-',
      jumlah: (json['jumlah'] as num?)?.toInt() ?? 0,
      harga: (json['harga'] as num?)?.toInt() ?? 0,
    );
  }
}
