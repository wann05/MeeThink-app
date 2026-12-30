import 'package:flutter/foundation.dart';

import '../models/booking.dart';
import '../services/api_service.dart';

enum TiketLoadStatus { loading, ready, error }

class TiketProvider extends ChangeNotifier {
  TiketProvider({
    required ApiService api,
    DateTime Function()? nowProvider,
  })  : _api = api,
        _nowProvider = nowProvider ?? DateTime.now;

  static const List<String> statusHistoryOptions = [
    'Semua Status',
    'Selesai',
    'Kadaluwarsa',
    'Gagal',
    'Dibatalkan',
  ];

  final ApiService _api;
  final DateTime Function() _nowProvider;

  TiketLoadStatus _status = TiketLoadStatus.loading;
  String? _errorMessage;
  List<Booking> _tickets = const [];
  String _searchHistory = '';
  String _statusHistory = 'Semua Status';

  TiketLoadStatus get status => _status;
  String? get errorMessage => _errorMessage;
  List<Booking> get tickets => _tickets;
  String get searchHistory => _searchHistory;
  String get statusHistory => _statusHistory;
  DateTime get currentNow => _nowProvider();
  bool get hasTickets => _tickets.isNotEmpty;

  List<Booking> get activeTickets {
    final now = _nowProvider();
    final list =
        _tickets.where((ticket) => ticket.isActiveAt(now)).toList()
          ..sort(
            (a, b) => (a.startAt?.millisecondsSinceEpoch ?? 0)
                .compareTo(b.startAt?.millisecondsSinceEpoch ?? 0),
          );
    return list;
  }

  List<Booking> get historyTickets {
    final now = _nowProvider();
    return _tickets
        .where((ticket) => ticket.isHistoryAt(now))
        .toList(growable: false);
  }

  List<Booking> get filteredHistoryTickets {
    final now = _nowProvider();
    final query = _searchHistory.trim().toLowerCase();
    return historyTickets.where((ticket) {
      final matchSearch = query.isEmpty ||
          ticket.ruangan.toLowerCase().contains(query) ||
          ticket.kursi.toLowerCase().contains(query) ||
          ticket.id.toLowerCase().contains(query) ||
          ticket.bookingId.toLowerCase().contains(query);
      final effectiveStatus = ticket.effectiveStatusAt(now);
      final matchStatus = _statusHistory == 'Semua Status' ||
          effectiveStatus == _statusHistory;
      return matchSearch && matchStatus;
    }).toList(growable: false);
  }

  bool get hasHistoryFilters =>
      _searchHistory.trim().isNotEmpty || _statusHistory != 'Semua Status';

  Future<void> load() async {
    _status = TiketLoadStatus.loading;
    _errorMessage = null;
    _emit();

    try {
      final response = await _api.request('/reservasi');
      final data = response['data'];
      final now = _nowProvider();
      _tickets = data is List
          ? data
              .whereType<Map<String, dynamic>>()
              .map((row) => Booking.fromApi(row, now: now))
              .toList(growable: false)
          : const <Booking>[];
      _status = TiketLoadStatus.ready;
    } on SessionRejectedException {
      _status = TiketLoadStatus.loading;
    } catch (error) {
      _errorMessage = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat tiket.',
      };
      _status = TiketLoadStatus.error;
    }
    _emit();
  }

  Future<TicketDetail> fetchDetail(String bookingId) async {
    final response = await _api.request('/reservasi/$bookingId');
    final data = response['data'] is Map<String, dynamic>
        ? response['data'] as Map<String, dynamic>
        : response;
    return TicketDetail.fromApi(data, now: _nowProvider());
  }

  void setSearchHistory(String value) {
    if (_searchHistory == value) return;
    _searchHistory = value;
    _emit();
  }

  void setStatusHistory(String value) {
    if (_statusHistory == value || !statusHistoryOptions.contains(value)) return;
    _statusHistory = value;
    _emit();
  }

  void resetHistoryFilters() {
    if (!hasHistoryFilters) return;
    _searchHistory = '';
    _statusHistory = 'Semua Status';
    _emit();
  }

  void _emit() {
    if (hasListeners) notifyListeners();
  }
}
