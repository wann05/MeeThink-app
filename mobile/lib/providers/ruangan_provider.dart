import 'package:flutter/foundation.dart';

import '../models/ruangan.dart';
import '../services/api_service.dart';

enum RuanganStatus { loading, ready, error }

class RuanganProvider extends ChangeNotifier {
  RuanganProvider({required ApiService api}) : _api = api;

  static const int kapasitasMinAbsolut = 1;
  static const int kapasitasMaxDefault = 30;

  final ApiService _api;

  RuanganStatus _status = RuanganStatus.loading;
  List<Ruangan> _rooms = const [];
  String? _errorMessage;

  String _search = '';
  String _kategori = 'Semua';
  int _kapasitasMin = kapasitasMinAbsolut;
  int _kapasitasMax = kapasitasMaxDefault;
  List<String> _selectedFasilitas = const [];

  RuanganStatus get status => _status;
  String? get errorMessage => _errorMessage;
  List<Ruangan> get rooms => _rooms;

  String get search => _search;
  String get kategori => _kategori;
  int get kapasitasMin => _kapasitasMin;
  int get kapasitasMax => _kapasitasMax;
  List<String> get selectedFasilitas => _selectedFasilitas;

  int get kapasitasSliderMax {
    var max = kapasitasMaxDefault;
    for (final room in _rooms) {
      if (room.kapasitasMax > max) max = room.kapasitasMax;
    }
    return max;
  }

  List<String> get kategoriOptions {
    final byId = <String, String>{};
    for (final room in _rooms) {
      if (room.categoryName.isEmpty) continue;
      byId.putIfAbsent(room.categoryId, () => room.categoryName);
    }
    final sorted = byId.entries.toList()
      ..sort((a, b) {
        final aId = int.tryParse(a.key);
        final bId = int.tryParse(b.key);
        if (aId != null && bId != null) return aId.compareTo(bId);
        return a.value.compareTo(b.value);
      });
    return ['Semua', ...sorted.map((entry) => entry.value)];
  }

  List<String> get fasilitasOptions {
    final names = <String>{};
    for (final room in _rooms) {
      names.addAll(room.fasilitas);
    }
    final sorted = names.toList()..sort();
    return sorted;
  }

  List<Ruangan> get filteredRooms {
    final query = _search.trim().toLowerCase();
    return _rooms.where((room) {
      final matchSearch = query.isEmpty ||
          [
            room.nama,
            room.caption,
            room.categoryName,
            room.jenisName,
            room.deskripsi,
            ...room.fasilitas,
          ].join(' ').toLowerCase().contains(query);
      final matchKategori =
          _kategori == 'Semua' || room.categoryName == _kategori;
      final matchKapasitas =
          room.kapasitasMax >= _kapasitasMin &&
          room.kapasitasMin <= _kapasitasMax;
      final matchFasilitas =
          _selectedFasilitas.every((item) => room.fasilitas.contains(item));
      return matchSearch && matchKategori && matchKapasitas && matchFasilitas;
    }).toList();
  }

  bool get hasActiveFilters =>
      _search.trim().isNotEmpty ||
      _kategori != 'Semua' ||
      _kapasitasMin != kapasitasMinAbsolut ||
      _kapasitasMax != kapasitasSliderMax ||
      _selectedFasilitas.isNotEmpty;

  Future<void> load() async {
    _status = RuanganStatus.loading;
    _errorMessage = null;
    _emit();

    try {
      final response = await _api.request('/ruangan');
      final data = response['data'];
      _rooms = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map(Ruangan.fromApi)
              .toList()
          : const <Ruangan>[];
      _kapasitasMax = kapasitasSliderMax;
      _status = RuanganStatus.ready;
    } on SessionRejectedException {
      _status = RuanganStatus.loading;
    } catch (error) {
      _errorMessage = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat daftar ruangan.',
      };
      _status = RuanganStatus.error;
    }
    _emit();
  }

  void setSearch(String value) {
    if (_search == value) return;
    _search = value;
    _emit();
  }

  void setKategori(String value) {
    if (_kategori == value || !kategoriOptions.contains(value)) return;
    _kategori = value;
    _emit();
  }

  void setKapasitasMin(int value) {
    final next = value.clamp(kapasitasMinAbsolut, _kapasitasMax);
    if (_kapasitasMin == next) return;
    _kapasitasMin = next;
    _emit();
  }

  void setKapasitasMax(int value) {
    final next = value.clamp(_kapasitasMin, kapasitasSliderMax);
    if (_kapasitasMax == next) return;
    _kapasitasMax = next;
    _emit();
  }

  void toggleFasilitas(String fasilitas) {
    _selectedFasilitas = _selectedFasilitas.contains(fasilitas)
        ? _selectedFasilitas.where((item) => item != fasilitas).toList()
        : [..._selectedFasilitas, fasilitas];
    _emit();
  }

  void resetFilters() {
    _search = '';
    _kategori = 'Semua';
    _kapasitasMin = kapasitasMinAbsolut;
    _kapasitasMax = kapasitasSliderMax;
    _selectedFasilitas = const [];
    _emit();
  }

  void _emit() {
    if (hasListeners) notifyListeners();
  }
}
