import 'package:flutter/foundation.dart';

import '../models/transaksi_riwayat.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

enum RiwayatTransaksiStatus { loading, ready, error }

class RiwayatTransaksiProvider extends ChangeNotifier {
  RiwayatTransaksiProvider({required ApiService api})
      : _authService = AuthService(api);

  static const List<String> filterOptions = ['Semua', 'Tiket', 'MeeFood'];

  final AuthService _authService;

  RiwayatTransaksiStatus _status = RiwayatTransaksiStatus.loading;
  List<TransaksiRiwayat> _items = const [];
  String? _errorMessage;
  String _selectedFilter = 'Semua';
  String _searchQuery = '';

  RiwayatTransaksiStatus get status => _status;
  List<TransaksiRiwayat> get items => _items;
  String? get errorMessage => _errorMessage;
  String get selectedFilter => _selectedFilter;
  String get searchQuery => _searchQuery;

  int get totalCount => _items.length;
  int get berhasilCount =>
      _items.where((t) => t.status == 'Berhasil').length;
  int get menungguCount =>
      _items.where((t) => t.status == 'Menunggu Pembayaran').length;

  bool get hasFilters =>
      _selectedFilter != 'Semua' || _searchQuery.trim().isNotEmpty;

  List<TransaksiRiwayat> get filteredItems {
    final query = _searchQuery.trim().toLowerCase();
    return _items.where((item) {
      final matchFilter = switch (_selectedFilter) {
        'Tiket' => item.isTiket,
        'MeeFood' => item.isMeeFood,
        _ => true,
      };
      if (!matchFilter) return false;
      if (query.isEmpty) return true;
      return item.id.toLowerCase().contains(query) ||
          item.kodeSumber.toLowerCase().contains(query) ||
          (item.booking?.ruangan.toLowerCase().contains(query) ?? false) ||
          (item.pesanan?.kode.toLowerCase().contains(query) ?? false) ||
          (item.pesanan?.meja.toLowerCase().contains(query) ?? false);
    }).toList(growable: false);
  }

  Future<void> load() async {
    _status = RiwayatTransaksiStatus.loading;
    _errorMessage = null;
    _emit();

    try {
      _items = await _authService.getMyTransaksi();
      _status = RiwayatTransaksiStatus.ready;
    } on SessionRejectedException {
      _status = RiwayatTransaksiStatus.loading;
    } catch (error) {
      _errorMessage = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat riwayat transaksi.',
      };
      _status = RiwayatTransaksiStatus.error;
    }
    _emit();
  }

  void setFilter(String filter) {
    if (_selectedFilter == filter || !filterOptions.contains(filter)) return;
    _selectedFilter = filter;
    _emit();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _emit();
  }

  void resetFilters() {
    if (!hasFilters) return;
    _selectedFilter = 'Semua';
    _searchQuery = '';
    _emit();
  }

  void _emit() {
    if (hasListeners) notifyListeners();
  }
}
