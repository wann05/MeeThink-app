import 'package:flutter/foundation.dart';

import '../models/booking.dart';
import '../models/transaksi.dart';
import '../services/api_service.dart';

enum BerandaStatus { loading, ready, error }

class BerandaProvider extends ChangeNotifier {
  BerandaProvider({required ApiService api}) : _api = api;

  final ApiService _api;

  BerandaStatus _status = BerandaStatus.loading;
  List<Booking> _bookings = const [];
  List<Transaksi> _transactions = const [];
  String? _errorMessage;

  BerandaStatus get status => _status;
  String? get errorMessage => _errorMessage;

  List<Booking> get activeBookings {
    final list = _bookings.where((booking) => booking.isActive).toList()
      ..sort(
        (a, b) => (a.tanggalPenggunaan?.millisecondsSinceEpoch ?? 0).compareTo(
          b.tanggalPenggunaan?.millisecondsSinceEpoch ?? 0,
        ),
      );
    return list;
  }

  Booking? get tiketUtama =>
      activeBookings.isEmpty ? null : activeBookings.first;

  List<Booking> get bookingLainnya => activeBookings.skip(1).toList();

  List<Transaksi> get transaksiTerbaru => _transactions.take(5).toList();

  int get totalBooking => _bookings.length;
  int get bookingAktif => activeBookings.length;
  int get belumBayar => _transactions
      .where((transaction) => transaction.status == 'Menunggu Pembayaran')
      .length;

  Future<void> load() async {
    _status = BerandaStatus.loading;
    _errorMessage = null;
    _emit();

    try {
      final results = await Future.wait([
        _api.request('/reservasi'),
        _api.request('/transaksi/saya'),
      ]);
      final bookingData = results[0]['data'];
      final transactionData = results[1]['data'];

      _bookings = bookingData is List
          ? bookingData
              .whereType<Map<String, dynamic>>()
              .map(Booking.fromApi)
              .toList()
          : const <Booking>[];
      _transactions = transactionData is List
          ? transactionData
              .whereType<Map<String, dynamic>>()
              .map(Transaksi.fromApi)
              .toList()
          : const <Transaksi>[];
      _status = BerandaStatus.ready;
    } on SessionRejectedException {
      _status = BerandaStatus.loading;
    } catch (error) {
      _errorMessage = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat beranda.',
      };
      _status = BerandaStatus.error;
    }
    _emit();
  }

  void _emit() {
    if (hasListeners) notifyListeners();
  }
}
