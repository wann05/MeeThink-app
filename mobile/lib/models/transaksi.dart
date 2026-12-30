import '../utils/format.dart';

class Transaksi {
  final String id;
  final String jenis;
  final DateTime? tanggal;
  final String metode;
  final String status;
  final num total;

  const Transaksi({
    required this.id,
    required this.jenis,
    this.tanggal,
    required this.metode,
    required this.status,
    required this.total,
  });

  factory Transaksi.fromApi(Map<String, dynamic> row) {
    return Transaksi(
      id: (row['id'] ?? '-').toString(),
      jenis: (row['jenis'] ?? '-').toString(),
      tanggal: parseDate(row['tanggal']),
      metode: (row['metode'] ?? '-').toString(),
      status: (row['status'] ?? '-').toString(),
      total: num.tryParse((row['total'] ?? 0).toString()) ?? 0,
    );
  }
}
