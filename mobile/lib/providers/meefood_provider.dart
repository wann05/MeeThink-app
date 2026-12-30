import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../models/meefood.dart';
import '../services/api_service.dart';

enum MeeFoodLoadStatus { loading, ready, error }

class MeeFoodProvider extends ChangeNotifier {
  MeeFoodProvider({
    required ApiService api,
    DateTime Function()? nowProvider,
  })  : _api = api,
        _nowProvider = nowProvider ?? DateTime.now;

  static const int maxItemQuantity = 99;
  static const List<String> kategoriMenuOptions = ['Semua', 'Makanan', 'Minuman'];
  static const List<String> statusOrderOptions = [
    'Semua Status',
    'Menunggu Pembayaran',
    'Selesai',
    'Kadaluwarsa',
    'Gagal',
  ];

  final ApiService _api;
  final DateTime Function() _nowProvider;

  MeeFoodLoadStatus _status = MeeFoodLoadStatus.loading;
  String? _errorMessage;

  List<MeeFoodTicket> _tickets = const [];
  MeeFoodTicket? _selectedTicket;
  List<MenuItem> _menus = const [];

  String _searchMenu = '';
  String _kategoriMenu = 'Semua';

  final Map<String, int> _cart = {};
  String _metodePembayaran = '';

  bool _submitting = false;
  String? _checkoutError;
  bool _uncertainOrderFailure = false;

  List<MeeFoodOrder> _orders = const [];
  bool _ordersLoading = false;
  String? _ordersError;
  String _searchOrders = '';
  String _statusOrders = 'Semua Status';

  MeeFoodLoadStatus get status => _status;
  String? get errorMessage => _errorMessage;
  DateTime get currentNow => _nowProvider();
  List<MeeFoodTicket> get tickets => _tickets;
  MeeFoodTicket? get selectedTicket => _selectedTicket;
  List<MenuItem> get menus => _menus;

  String get searchMenu => _searchMenu;
  String get kategoriMenu => _kategoriMenu;

  Map<String, int> get cart => UnmodifiableMapView(_cart);
  String get metodePembayaran => _metodePembayaran;
  bool get submitting => _submitting;
  String? get checkoutError => _checkoutError;
  bool get uncertainOrderFailure => _uncertainOrderFailure;

  List<MeeFoodOrder> get orders => _orders;
  bool get ordersLoading => _ordersLoading;
  String? get ordersError => _ordersError;
  String get searchOrders => _searchOrders;
  String get statusOrders => _statusOrders;

  List<MenuItem> get filteredMenus {
    final query = _searchMenu.trim().toLowerCase();
    return _menus.where((menu) {
      final matchSearch =
          query.isEmpty || menu.nama.toLowerCase().contains(query);
      final matchCategory =
          _kategoriMenu == 'Semua' || menu.kategori == _kategoriMenu;
      return matchSearch && matchCategory;
    }).toList(growable: false);
  }

  List<MeeFoodOrderItem> get selectedItems {
    return _menus
        .where((menu) => (_cart[menu.id] ?? 0) > 0)
        .map(
          (menu) => MeeFoodOrderItem(
            menuId: menu.id,
            nama: menu.nama,
            jumlah: _cart[menu.id]!,
            harga: menu.harga,
          ),
        )
        .toList(growable: false);
  }

  int get totalItemCount =>
      selectedItems.fold(0, (sum, item) => sum + item.jumlah);

  int get subtotal =>
      selectedItems.fold(0, (sum, item) => sum + item.subtotal);

  List<MeeFoodOrder> get filteredOrders {
    final now = _nowProvider();
    final query = _searchOrders.trim().toLowerCase();
    return _orders.where((order) {
      final matchSearch = query.isEmpty ||
          order.id.toLowerCase().contains(query) ||
          order.namaPemesan.toLowerCase().contains(query) ||
          order.meja.toLowerCase().contains(query);
      final effectiveStatus = order.effectiveStatusAt(now);
      final matchStatus =
          _statusOrders == 'Semua Status' || effectiveStatus == _statusOrders;
      return matchSearch && matchStatus;
    }).toList(growable: false);
  }

  int get pendingOrderCount {
    final now = _nowProvider();
    return _orders
        .where((o) => o.effectiveStatusAt(now) == 'Menunggu Pembayaran')
        .length;
  }

  bool get hasOrderFilters =>
      _searchOrders.trim().isNotEmpty || _statusOrders != 'Semua Status';

  Future<void> load() async {
    _status = MeeFoodLoadStatus.loading;
    _errorMessage = null;
    _ordersLoading = true;
    _ordersError = null;
    _emit();

    try {
      final results = await Future.wait([
        _fetchTickets(),
        _fetchMenus(),
        _fetchOrdersSafe(),
      ]);

      final nextTickets = results[0] as List<MeeFoodTicket>;
      final nextMenus = results[1] as List<MenuItem>;
      final orderResult = results[2] as ({List<MeeFoodOrder>? orders, String? error});

      _applyTickets(nextTickets);
      _menus = nextMenus;
      if (orderResult.orders != null) {
        _orders = orderResult.orders!;
        _ordersError = null;
      } else {
        _ordersError = orderResult.error;
      }
      _ordersLoading = false;
      _status = MeeFoodLoadStatus.ready;
    } on SessionRejectedException {
      _ordersLoading = false;
      _status = MeeFoodLoadStatus.loading;
    } catch (error) {
      _ordersLoading = false;
      _errorMessage = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat data MeeFood.',
      };
      _status = MeeFoodLoadStatus.error;
    }
    _emit();
  }

  Future<List<MeeFoodTicket>> _fetchTickets() async {
    final response = await _api.request('/reservasi');
    final data = response['data'];
    final now = _nowProvider();
    final list = data is List
        ? data
            .whereType<Map<String, dynamic>>()
            .where((row) => MeeFoodTicket.isTiketAktif(row, now: now))
            .map(MeeFoodTicket.fromApi)
            .toList()
        : <MeeFoodTicket>[];
    list.sort(
      (a, b) => (a.startAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(b.startAt?.millisecondsSinceEpoch ?? 0),
    );
    return list;
  }

  Future<List<MenuItem>> _fetchMenus() async {
    final response = await _api.request('/menu');
    final data = response['data'];
    return data is List
        ? data
            .whereType<Map<String, dynamic>>()
            .map(MenuItem.fromApi)
            .where((item) => item.id.isNotEmpty && item.isAvailable)
            .toList(growable: false)
        : const <MenuItem>[];
  }

  Future<({List<MeeFoodOrder>? orders, String? error})> _fetchOrdersSafe() async {
    try {
      final orders = await _fetchOrders();
      return (orders: orders, error: null);
    } on SessionRejectedException {
      rethrow;
    } catch (error) {
      final msg = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat pesanan Mee Food.',
      };
      return (orders: null, error: msg);
    }
  }

  Future<List<MeeFoodOrder>> _fetchOrders() async {
    final response = await _api.request('/meefood/orders');
    final data = response['data'];
    return data is List
        ? data
            .whereType<Map<String, dynamic>>()
            .map(MeeFoodOrder.fromApi)
            .toList(growable: false)
        : const <MeeFoodOrder>[];
  }

  void _applyTickets(List<MeeFoodTicket> nextTickets) {
    final previousId = _selectedTicket?.id;
    _tickets = nextTickets;

    if (nextTickets.isEmpty) {
      _selectedTicket = null;
      if (previousId != null) {
        _cart.clear();
        _checkoutError = null;
        _uncertainOrderFailure = false;
      }
      return;
    }

    if (previousId != null) {
      for (final ticket in nextTickets) {
        if (ticket.id == previousId) {
          _selectedTicket = ticket;
          return;
        }
      }
    }

    _selectedTicket = nextTickets.first;
    if (previousId != null && previousId != _selectedTicket?.id) {
      _cart.clear();
      _checkoutError = null;
      _uncertainOrderFailure = false;
    }
  }

  Future<void> loadOrders() async {
    _ordersLoading = true;
    _ordersError = null;
    _emit();

    try {
      _orders = await _fetchOrders();
      _ordersError = null;
    } on SessionRejectedException {
      _ordersLoading = false;
      _emit();
      rethrow;
    } catch (error) {
      _ordersError = switch (error) {
        ApiException() || RefreshUnavailableException() => error.toString(),
        _ => 'Gagal memuat pesanan Mee Food.',
      };
    } finally {
      _ordersLoading = false;
      _emit();
    }
  }

  Future<void> loadMenus() async {
    try {
      _menus = await _fetchMenus();
      _emit();
    } on SessionRejectedException {
      rethrow;
    } catch (_) {}
  }

  Future<void> loadTickets() async {
    try {
      _applyTickets(await _fetchTickets());
      _emit();
    } on SessionRejectedException {
      rethrow;
    } catch (_) {}
  }

  void selectTicket(MeeFoodTicket ticket) {
    if (_selectedTicket?.id == ticket.id) return;
    _selectedTicket = ticket;
    _cart.clear();
    _metodePembayaran = '';
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void selectMenu(String menuId) {
    if ((_cart[menuId] ?? 0) > 0) return;
    _cart[menuId] = 1;
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void increaseMenu(String menuId) {
    final current = _cart[menuId] ?? 0;
    if (current >= maxItemQuantity) return;
    _cart[menuId] = current + 1;
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void decreaseMenu(String menuId) {
    final current = _cart[menuId] ?? 0;
    if (current <= 0) return;
    if (current == 1) {
      _cart.remove(menuId);
    } else {
      _cart[menuId] = current - 1;
    }
    _checkoutError = null;
    _emit();
  }

  void clearCart() {
    if (_cart.isEmpty &&
        _metodePembayaran.isEmpty &&
        _checkoutError == null &&
        !_uncertainOrderFailure) {
      return;
    }
    _cart.clear();
    _metodePembayaran = '';
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void setMetodePembayaran(String metode) {
    if (_metodePembayaran == metode) return;
    _metodePembayaran = metode;
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void clearCheckoutError() {
    if (_checkoutError == null && !_uncertainOrderFailure) return;
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();
  }

  void setSearchMenu(String value) {
    if (_searchMenu == value) return;
    _searchMenu = value;
    _emit();
  }

  void setKategoriMenu(String value) {
    if (_kategoriMenu == value || !kategoriMenuOptions.contains(value)) return;
    _kategoriMenu = value;
    _emit();
  }

  void resetMenuFilters() {
    _searchMenu = '';
    _kategoriMenu = 'Semua';
    _emit();
  }

  void setSearchOrders(String value) {
    if (_searchOrders == value) return;
    _searchOrders = value;
    _emit();
  }

  void setStatusOrders(String value) {
    if (_statusOrders == value || !statusOrderOptions.contains(value)) return;
    _statusOrders = value;
    _emit();
  }

  void resetOrderFilters() {
    _searchOrders = '';
    _statusOrders = 'Semua Status';
    _emit();
  }

  void updateOrderFromStatus(
    String midtransOrderId, {
    required String paymentStatus,
    DateTime? expiresAt,
    int? total,
  }) {
    var changed = false;
    final updated = _orders.map((order) {
      if (order.midtransOrderId == midtransOrderId) {
        changed = true;
        return order.copyWithPayment(
          paymentStatus: paymentStatus,
          expiresAt: expiresAt,
          total: total,
        );
      }
      return order;
    }).toList(growable: false);

    if (changed) {
      _orders = updated;
      _emit();
    }
  }

  Future<MeeFoodOrder?> submitOrder() async {
    if (_submitting) return null;

    final ticket = _selectedTicket;
    final items = selectedItems;
    if (ticket == null) {
      _checkoutError = 'Pilih tiket aktif terlebih dahulu.';
      _uncertainOrderFailure = false;
      _emit();
      return null;
    }
    if (items.isEmpty) {
      _checkoutError = 'Minimal satu menu harus dipilih.';
      _uncertainOrderFailure = false;
      _emit();
      return null;
    }
    if (_metodePembayaran.isEmpty) {
      _checkoutError = 'Metode pembayaran wajib dipilih.';
      _uncertainOrderFailure = false;
      _emit();
      return null;
    }

    _submitting = true;
    _checkoutError = null;
    _uncertainOrderFailure = false;
    _emit();

    try {
      final response = await _api.request(
        '/meefood/orders',
        method: 'POST',
        body: {
          'bookingId': ticket.id,
          'metodePembayaran': _metodePembayaran,
          'items': [
            for (final item in items)
              {'menuId': item.menuId, 'jumlah': item.jumlah},
          ],
        },
      );

      final rawData = response['data'] is Map<String, dynamic>
          ? response['data'] as Map<String, dynamic>
          : response;
      final created = MeeFoodOrder.fromApi(rawData);

      _cart.clear();
      _metodePembayaran = '';
      _orders = [created, ..._orders];
      _emit();

      await _reloadOrdersSafely(keepExistingOnError: true);
      return created;
    } on SessionRejectedException {
      rethrow;
    } on RefreshUnavailableException catch (e) {
      _uncertainOrderFailure = true;
      _checkoutError =
          '${e.message}. Pesanan mungkin sudah tercatat — cek Riwayat sebelum memesan lagi.';
      await _reloadOrdersSafely(keepExistingOnError: true);
      return null;
    } on ApiException catch (e) {
      final isServerOrMidtransError = (e.status != null &&
              (e.status! >= 500 || e.status == 408)) ||
          (e.code?.startsWith('MIDTRANS_') ?? false);

      if (isServerOrMidtransError) {
        _uncertainOrderFailure = true;
        _checkoutError =
            '${e.message}. Pesanan mungkin sudah tercatat — cek Riwayat sebelum memesan lagi.';
        await _reloadOrdersSafely(keepExistingOnError: true);
        return null;
      }

      _uncertainOrderFailure = false;
      _checkoutError = e.message;
      final lowerMsg = e.message.toLowerCase();
      if (lowerMsg.contains('menu tidak tersedia') ||
          lowerMsg.contains('habis')) {
        await loadMenus();
      } else if (e.code == 'TICKET_EXPIRED' || e.code == 'TICKET_NOT_ACTIVE') {
        await loadTickets();
      }
      return null;
    } catch (_) {
      _uncertainOrderFailure = true;
      _checkoutError =
          'Terjadi gangguan saat mengirim pesanan. Pesanan mungkin sudah tercatat — cek Riwayat sebelum memesan lagi.';
      await _reloadOrdersSafely(keepExistingOnError: true);
      return null;
    } finally {
      _submitting = false;
      _emit();
    }
  }

  Future<void> _reloadOrdersSafely({required bool keepExistingOnError}) async {
    _ordersLoading = true;
    _emit();
    try {
      _orders = await _fetchOrders();
      _ordersError = null;
    } on SessionRejectedException {
      rethrow;
    } catch (error) {
      if (!keepExistingOnError) {
        _ordersError = error.toString();
      }
    } finally {
      _ordersLoading = false;
      _emit();
    }
  }

  void _emit() {
    if (hasListeners) notifyListeners();
  }
}
