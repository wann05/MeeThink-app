import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:mobile/models/meefood.dart';
import 'package:mobile/providers/meefood_provider.dart';
import 'package:mobile/services/api_config.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/utils/url_gambar.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<({String method, Uri url, Map<String, dynamic>? body})> requests =
      [];

  int countPath(String suffix, {String? method}) => requests
      .where(
        (r) =>
            r.url.path.endsWith(suffix) &&
            (method == null || r.method == method),
      )
      .length;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    Map<String, dynamic>? bodyMap;
    if (request is http.Request && request.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(request.body);
        if (decoded is Map<String, dynamic>) bodyMap = decoded;
      } catch (_) {}
    }
    requests.add((method: request.method, url: request.url, body: bodyMap));
    final response = await _handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

ApiService _makeApi(_FakeClient client) {
  FlutterSecureStorage.setMockInitialValues({
    ApiService.accessTokenKey: 'access-token',
    ApiService.refreshTokenKey: 'refresh-token',
    ApiService.userKey: jsonEncode({
      'id': '1',
      'name': 'Wandy',
      'email': 'wandy@example.com',
      'role': 'user',
    }),
  });
  return ApiService(storage: const FlutterSecureStorage(), client: client);
}

Map<String, dynamic> _bookingRow({
  required String id,
  required String roomName,
  required String desk,
  required String ticketStatus,
  required String paymentStatus,
  required DateTime startAt,
  required DateTime endAt,
}) {
  return {
    'id': id,
    'bookingCode': 'BK-$id',
    'roomName': roomName,
    'nomorUnit': desk,
    'ticketStatus': ticketStatus,
    'paymentStatus': paymentStatus,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'qrToken': 'qr-$id',
  };
}

Map<String, dynamic> _menuRow({
  required String id,
  required String name,
  String category = 'makanan',
  int price = 25000,
  String status = 'tersedia',
  String photoUrl = 'https://drive.google.com/file/d/1234567890abcdef/view',
}) {
  return {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'status': status,
    'photo_url': photoUrl,
  };
}

Map<String, dynamic> _orderRow({
  required String id,
  String metode = 'QRIS',
  String paymentStatus = 'menunggu_pembayaran',
  String? status,
  DateTime? expiresAt,
  String meja = 'A3',
  String namaPemesan = 'Wandy',
  String? midtransOrderId,
}) {
  return {
    'id': id,
    'pesananId': '10',
    'transaksiId': '20',
    'transactionCode': 'TR-$id',
    'midtransOrderId': midtransOrderId ?? 'TR-$id',
    'createdAt': '2026-12-30T03:00:00.000Z',
    'namaPemesan': namaPemesan,
    'meja': meja,
    'items': [
      {'nama': 'Nasi Goreng', 'jumlah': 2, 'harga': 25000},
    ],
    'total': 50000,
    'metodePembayaran': metode,
    'paymentStatus': paymentStatus,
    if (status != null) 'status': status,
    'expiresAt': expiresAt?.toIso8601String(),
    'qrUrl': '',
    'qrString': 'qris-payload-$id',
  };
}

void main() {
  test('urlGambarDrive maps Google Drive URLs to backend proxy and fallback', () {
    const fileId = '1AbCdEfGhIjKlMnOpQrSt';
    expect(
      urlGambarDrive('https://drive.google.com/file/d/$fileId/view'),
      '${ApiConfig.baseUrl}/gambar/$fileId',
    );
    expect(
      urlGambarDrive('https://drive.google.com/thumbnail?id=$fileId&sz=w800'),
      '${ApiConfig.baseUrl}/gambar/$fileId',
    );
    expect(
      urlGambarDrive('https://lh3.googleusercontent.com/d/$fileId=w1600'),
      '${ApiConfig.baseUrl}/gambar/$fileId',
    );
    expect(
      urlGambarLangsungDrive('https://drive.google.com/file/d/$fileId/view'),
      'https://lh3.googleusercontent.com/d/$fileId=w1600',
    );
    expect(
      urlGambarDrive('https://cdn.example.com/menu.jpg'),
      'https://cdn.example.com/menu.jpg',
    );
    expect(urlGambarDrive(null), '');
  });

  test('MeeFoodTicket.isTiketAktif enforces web and backend policy', () {
    final now = DateTime.utc(2026, 12, 30, 5, 0); // 12:00 WIB

    expect(
      MeeFoodTicket.isTiketAktif(
        _bookingRow(
          id: '1',
          roomName: 'Room A',
          desk: 'A1',
          ticketStatus: 'check_in',
          paymentStatus: 'berhasil',
          startAt: now.subtract(const Duration(hours: 1)),
          endAt: now.add(const Duration(hours: 1)),
        ),
        now: now,
      ),
      isTrue,
    );

    // Paid future booking (belum_check_in) is allowed
    expect(
      MeeFoodTicket.isTiketAktif(
        _bookingRow(
          id: '2',
          roomName: 'Room B',
          desk: 'B2',
          ticketStatus: 'belum_check_in',
          paymentStatus: 'berhasil',
          startAt: now.add(const Duration(hours: 2)),
          endAt: now.add(const Duration(hours: 4)),
        ),
        now: now,
      ),
      isTrue,
    );

    // Unpaid / pending payment is NOT allowed
    expect(
      MeeFoodTicket.isTiketAktif(
        _bookingRow(
          id: '3',
          roomName: 'Room C',
          desk: 'C1',
          ticketStatus: 'belum_check_in',
          paymentStatus: 'menunggu_pembayaran',
          startAt: now.add(const Duration(hours: 1)),
          endAt: now.add(const Duration(hours: 2)),
        ),
        now: now,
      ),
      isFalse,
    );

    // Ended ticket (now >= endAt) is NOT allowed
    expect(
      MeeFoodTicket.isTiketAktif(
        _bookingRow(
          id: '4',
          roomName: 'Room D',
          desk: 'D1',
          ticketStatus: 'check_in',
          paymentStatus: 'berhasil',
          startAt: now.subtract(const Duration(hours: 2)),
          endAt: now,
        ),
        now: now,
      ),
      isFalse,
    );

    // Selesai ticket is NOT allowed
    expect(
      MeeFoodTicket.isTiketAktif(
        _bookingRow(
          id: '5',
          roomName: 'Room E',
          desk: 'E1',
          ticketStatus: 'selesai',
          paymentStatus: 'berhasil',
          startAt: now.subtract(const Duration(hours: 1)),
          endAt: now.add(const Duration(hours: 1)),
        ),
        now: now,
      ),
      isFalse,
    );
  });

  test('MeeFoodOrder normalizes status and QRIS expiry helpers', () {
    final now = DateTime.utc(2026, 12, 30, 5, 0);

    final expiredQris = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-1',
        paymentStatus: 'menunggu_pembayaran',
        expiresAt: now.subtract(const Duration(seconds: 1)),
      ),
    );
    expect(expiredQris.items.single.menuId, '');
    expect(expiredQris.isExpiredAt(now), isTrue);
    expect(expiredQris.effectiveStatusAt(now), 'Kadaluwarsa');
    expect(expiredQris.canPayQrisAt(now), isFalse);

    final backendKedaluwarsa = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-2',
        paymentStatus: 'kadaluwarsa',
        status: 'Kedaluwarsa',
      ),
    );
    expect(backendKedaluwarsa.status, 'Kadaluwarsa');

    final activeQris = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-3',
        paymentStatus: 'menunggu_pembayaran',
        expiresAt: now.add(const Duration(minutes: 9)),
      ),
    );
    expect(activeQris.canPayQrisAt(now), isTrue);
    expect(activeQris.effectiveStatusAt(now), 'Menunggu Pembayaran');

    final cashOrder = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-4',
        metode: 'Bayar di Kasir',
        paymentStatus: 'menunggu_pembayaran',
        expiresAt: null,
      ),
    );
    expect(cashOrder.isQris, isFalse);
    expect(cashOrder.isExpiredAt(now), isFalse);
    expect(cashOrder.canPayQrisAt(now), isFalse);
  });

  test('MeeFoodProvider loads tickets, menus, orders and manages cart/filters', () async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '2',
                roomName: 'Ruang Besok',
                desk: 'B1',
                ticketStatus: 'belum_check_in',
                paymentStatus: 'berhasil',
                startAt: now.add(const Duration(days: 1)),
                endAt: now.add(const Duration(days: 1, hours: 2)),
              ),
              _bookingRow(
                id: '1',
                roomName: 'Ruang Terdekat',
                desk: 'A3',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                startAt: now.subtract(const Duration(minutes: 30)),
                endAt: now.add(const Duration(minutes: 90)),
              ),
              _bookingRow(
                id: '9',
                roomName: 'Ruang Pending',
                desk: 'C1',
                ticketStatus: 'pending',
                paymentStatus: 'menunggu_pembayaran',
                startAt: now,
                endAt: now.add(const Duration(hours: 1)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(
          jsonEncode({
            'data': [
              _menuRow(id: '101', name: 'Nasi Goreng', category: 'makanan', price: 25000),
              _menuRow(id: '102', name: 'Es Teh', category: 'minuman', price: 8000),
              _menuRow(
                id: '103',
                name: 'Roti Habis',
                category: 'makanan',
                price: 15000,
                status: 'habis',
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders')) {
        return http.Response(
          jsonEncode({
            'data': [
              _orderRow(
                id: 'MF-1',
                paymentStatus: 'menunggu_pembayaran',
                expiresAt: now.add(const Duration(minutes: 5)),
                midtransOrderId: 'TR-1',
              ),
              _orderRow(
                id: 'MF-2',
                paymentStatus: 'berhasil',
                meja: 'B1',
                namaPemesan: 'Budi',
              ),
            ],
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final provider = MeeFoodProvider(
      api: _makeApi(client),
      nowProvider: () => now,
    );
    await provider.load();

    expect(provider.status, MeeFoodLoadStatus.ready);
    expect(provider.tickets.map((t) => t.id), ['1', '2']);
    expect(provider.selectedTicket?.id, '1');
    expect(provider.menus.map((m) => m.id), ['101', '102']);
    expect(provider.pendingOrderCount, 1);

    // Filter menus
    provider.setKategoriMenu('Minuman');
    expect(provider.filteredMenus.map((m) => m.nama), ['Es Teh']);
    provider.setKategoriMenu('Semua');
    provider.setSearchMenu('nasi');
    expect(provider.filteredMenus.map((m) => m.nama), ['Nasi Goreng']);
    provider.resetMenuFilters();
    expect(provider.filteredMenus.length, 2);

    // Cart operations & cap at 99
    provider.selectMenu('101');
    provider.selectMenu('101'); // no-op when already > 0
    provider.increaseMenu('101');
    provider.selectMenu('102');
    expect(provider.totalItemCount, 3);
    expect(provider.subtotal, 58000);

    for (var i = 0; i < 110; i++) {
      provider.increaseMenu('102');
    }
    expect(provider.cart['102'], 99);

    provider.decreaseMenu('101');
    provider.decreaseMenu('101');
    expect(provider.cart.containsKey('101'), isFalse);

    // Switching ticket resets cart
    provider.selectTicket(provider.tickets[1]);
    expect(provider.selectedTicket?.id, '2');
    expect(provider.cart, isEmpty);

    // Filter orders & live status sync
    provider.setStatusOrders('Selesai');
    expect(provider.filteredOrders.map((o) => o.id), ['MF-2']);
    provider.resetOrderFilters();
    provider.setSearchOrders('budi');
    expect(provider.filteredOrders.map((o) => o.id), ['MF-2']);
    provider.resetOrderFilters();

    provider.updateOrderFromStatus('TR-1', paymentStatus: 'berhasil');
    expect(provider.pendingOrderCount, 0);
    expect(provider.orders.first.status, 'Selesai');
  });

  test('submitOrder sends POST /meefood/orders once, prevents double submit, and clears cart on 201', () async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    final postCompleter = Completer<http.Response>();
    var ordersPollCount = 0;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Room A',
                desk: 'A3',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(
          jsonEncode({
            'data': [_menuRow(id: '101', name: 'Nasi Goreng', price: 25000)],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        ordersPollCount++;
        return http.Response(
          jsonEncode({
            'data': [
              if (ordersPollCount > 1)
                _orderRow(
                  id: 'MF-NEW',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: now.add(const Duration(minutes: 10)),
                ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        return postCompleter.future;
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final provider = MeeFoodProvider(
      api: _makeApi(client),
      nowProvider: () => now,
    );
    await provider.load();
    provider.selectMenu('101');
    provider.increaseMenu('101');
    provider.setMetodePembayaran('QRIS');

    final f1 = provider.submitOrder();
    final f2 = provider.submitOrder(); // blocked while submitting

    expect(provider.submitting, isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(client.countPath('/meefood/orders', method: 'POST'), 1);

    postCompleter.complete(
      http.Response(
        jsonEncode({
          'data': _orderRow(
            id: 'MF-NEW',
            paymentStatus: 'menunggu_pembayaran',
            expiresAt: now.add(const Duration(minutes: 10)),
          ),
        }),
        201,
      ),
    );

    final created = await f1;
    final ignored = await f2;

    expect(created?.id, 'MF-NEW');
    expect(ignored, isNull);
    expect(provider.submitting, isFalse);
    expect(provider.cart, isEmpty);
    expect(provider.checkoutError, isNull);
    expect(provider.uncertainOrderFailure, isFalse);
    expect(client.requests.firstWhere((r) => r.method == 'POST').body, {
      'bookingId': '1',
      'metodePembayaran': 'QRIS',
      'items': [
        {'menuId': '101', 'jumlah': 2},
      ],
    });
  });

  test('submitOrder does NOT auto-retry on timeout, reloads orders, and keeps cart', () async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    var getOrdersCount = 0;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Room A',
                desk: 'A3',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(
          jsonEncode({
            'data': [_menuRow(id: '101', name: 'Nasi Goreng', price: 25000)],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        getOrdersCount++;
        return http.Response(
          jsonEncode({
            'data': [
              if (getOrdersCount > 1) _orderRow(id: 'MF-RECORDED'),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        throw TimeoutException('Timed out');
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final provider = MeeFoodProvider(
      api: _makeApi(client),
      nowProvider: () => now,
    );
    await provider.load();
    provider.selectMenu('101');
    provider.setMetodePembayaran('QRIS');

    final result = await provider.submitOrder();

    expect(result, isNull);
    expect(client.countPath('/meefood/orders', method: 'POST'), 1);
    expect(client.countPath('/meefood/orders', method: 'GET'), 2);
    expect(provider.uncertainOrderFailure, isTrue);
    expect(provider.checkoutError, contains('Riwayat'));
    expect(provider.cart['101'], 1);
    expect(provider.orders.map((o) => o.id), ['MF-RECORDED']);
  });

  test('submitOrder handles 5xx and 401 MIDTRANS_* without auto-retry, keeps cart, and reloads orders', () async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    var postAttempts = 0;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Room A',
                desk: 'A3',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(
          jsonEncode({
            'data': [_menuRow(id: '101', name: 'Nasi Goreng', price: 25000)],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': [_orderRow(id: 'MF-SERVER')]}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        postAttempts++;
        if (postAttempts == 1) {
          return http.Response(
            jsonEncode({
              'message': 'Gagal charge Midtrans',
              'code': 'MIDTRANS_CHARGE_FAILED',
            }),
            502,
          );
        }
        return http.Response(
          jsonEncode({
            'message': 'Kunci Midtrans tidak cocok',
            'code': 'MIDTRANS_ENV_MISMATCH',
          }),
          401,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final provider = MeeFoodProvider(
      api: _makeApi(client),
      nowProvider: () => now,
    );
    await provider.load();
    provider.selectMenu('101');
    provider.setMetodePembayaran('QRIS');

    // 1st attempt: 502 MIDTRANS_CHARGE_FAILED -> 1 POST, keeps cart, reloads orders
    expect(await provider.submitOrder(), isNull);
    expect(postAttempts, 1);
    expect(provider.uncertainOrderFailure, isTrue);
    expect(provider.checkoutError, contains('Riwayat'));
    expect(provider.cart['101'], 1);

    // 2nd manual attempt: 401 MIDTRANS_* -> no refresh, 1 POST, keeps cart, reloads orders
    expect(await provider.submitOrder(), isNull);
    expect(postAttempts, 2);
    expect(client.countPath('/auth/refresh'), 0);
    expect(provider.uncertainOrderFailure, isTrue);
    expect(provider.cart['101'], 1);
    expect(client.countPath('/meefood/orders', method: 'GET'), 3);
  });

  test('submitOrder refreshes menu on 400 unavailable menu without uncertain flag', () async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    var menuLoads = 0;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Room A',
                desk: 'A3',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        menuLoads++;
        return http.Response(
          jsonEncode({
            'data': [
              if (menuLoads == 1) _menuRow(id: '101', name: 'Nasi Goreng', price: 25000),
              _menuRow(id: '102', name: 'Es Teh', category: 'minuman', price: 8000),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'message': 'Menu tidak tersedia: 101',
            'code': 'VALIDATION_ERROR',
          }),
          400,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final provider = MeeFoodProvider(
      api: _makeApi(client),
      nowProvider: () => now,
    );
    await provider.load();
    provider.selectMenu('101');
    provider.setMetodePembayaran('Bayar di Kasir');

    final result = await provider.submitOrder();

    expect(result, isNull);
    expect(provider.uncertainOrderFailure, isFalse);
    expect(provider.checkoutError, 'Menu tidak tersedia: 101');
    expect(menuLoads, 2);
    expect(provider.menus.map((m) => m.id), ['102']);
  });
}
