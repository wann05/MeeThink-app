class RuanganFasilitas {
  const RuanganFasilitas({
    required this.id,
    required this.name,
    required this.icon,
  });

  final String id;
  final String name;
  final String icon;

  factory RuanganFasilitas.fromApi(Map<String, dynamic> json) {
    return RuanganFasilitas(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString().trim() ?? '',
      icon: json['icon']?.toString() ?? '',
    );
  }
}

class Ruangan {
  const Ruangan({
    required this.id,
    required this.nama,
    required this.caption,
    required this.deskripsi,
    required this.categoryId,
    required this.categoryName,
    required this.jenisId,
    required this.jenisName,
    required this.kapasitasMin,
    required this.kapasitasMax,
    required this.harga,
    required this.status,
    required this.photos,
    required this.fasilitas,
    required this.fasilitasDetail,
    required this.aturanPenggunaan,
  });

  final String id;
  final String nama;
  final String caption;
  final String deskripsi;
  final String categoryId;
  final String categoryName;
  final String jenisId;
  final String jenisName;
  final int kapasitasMin;
  final int kapasitasMax;
  final int harga;
  final String status;
  final List<String> photos;
  final List<String> fasilitas;
  final List<RuanganFasilitas> fasilitasDetail;
  final List<String> aturanPenggunaan;

  String? get imageUrl => photos.isEmpty ? null : photos.first;

  bool get isBookable => status == 'tersedia';

  String get kapasitasLabel {
    if (kapasitasMax <= 0) return '-';
    if (kapasitasMin > 0 && kapasitasMin != kapasitasMax) {
      return '$kapasitasMin-$kapasitasMax orang';
    }
    return '$kapasitasMax orang';
  }

  String get statusLabel {
    switch (status) {
      case 'tersedia':
        return 'Tersedia';
      case 'tidak_tersedia':
        return 'Tidak Tersedia';
      case 'dalam_perbaikan':
        return 'Dalam Perbaikan';
      default:
        return status.isEmpty ? '-' : status;
    }
  }

  factory Ruangan.fromApi(Map<String, dynamic> json) {
    final photoRows = (json['photos'] is List)
        ? (json['photos'] as List).whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    photoRows.sort(
      (a, b) => (num.tryParse(a['position']?.toString() ?? '0') ?? 0).compareTo(
        num.tryParse(b['position']?.toString() ?? '0') ?? 0,
      ),
    );
    final photos = photoRows
        .map((photo) => photo['url']?.toString().trim() ?? '')
        .where((url) => url.isNotEmpty)
        .toList();

    final fasilitasDetail = (json['fasilitas'] is List)
        ? (json['fasilitas'] as List)
            .whereType<Map<String, dynamic>>()
            .map(RuanganFasilitas.fromApi)
            .where((item) => item.name.isNotEmpty)
            .toList()
        : const <RuanganFasilitas>[];

    final aturanPenggunaan = (json['aturan_penggunaan'] is List)
        ? (json['aturan_penggunaan'] as List)
            .map(
              (item) => item is Map<String, dynamic>
                  ? item['aturan']?.toString().trim() ?? ''
                  : item?.toString().trim() ?? '',
            )
            .where((item) => item.isNotEmpty)
            .toList()
        : const <String>[];

    final capacity = int.tryParse(json['capacity_max']?.toString() ?? '') ?? 0;
    final price =
        num.tryParse(json['price_per_hour']?.toString() ?? '')?.round() ?? 0;

    return Ruangan(
      id: json['id']?.toString() ?? '',
      nama: json['name']?.toString().trim() ?? '',
      caption: json['caption']?.toString().trim() ?? '',
      deskripsi: json['description']?.toString().trim() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString().trim() ?? '',
      jenisId: json['jenis_id']?.toString() ?? '',
      jenisName: json['jenis_name']?.toString().trim() ?? '',
      kapasitasMin: capacity,
      kapasitasMax: capacity,
      harga: price,
      status: json['status']?.toString().trim() ?? '',
      photos: photos,
      fasilitas: fasilitasDetail.map((item) => item.name).toList(),
      fasilitasDetail: fasilitasDetail,
      aturanPenggunaan: aturanPenggunaan,
    );
  }
}
