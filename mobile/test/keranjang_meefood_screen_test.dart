import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/main.dart';
import 'package:mobile/models/meefood.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/meefood_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/meefood/keranjang_meefood_screen.dart';
import 'package:mobile/screens/meefood/meefood_screen.dart';
import 'package:mobile/screens/meefood/pembayaran_meefood_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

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
  required DateTime now,
}) {
  return {
    'id': id,
    'bookingCode': 'BK-$id',
    'roomName': 'Individual Desk A',
    'nomorUnit': 'A3',
    'ticketStatus': 'check_in',
    'paymentStatus': 'berhasil',
    'startAt': now.subtract(const Duration(minutes: 30)).toIso8601String(),
    'endAt': now.add(const Duration(hours: 2)).toIso8601String(),
    'qrToken': 'qr-$id',
  };
}

List<Map<String, dynamic>> _sampleMenus() {
  return [
    {
      'id': '101',
      'name': 'Nasi Goreng',
      'category': 'makanan',
      'price': 25000,
      'status': 'tersedia',
      'photo_url': '',
    },
    {
      'id': '102',
      'name': 'Es Teh',
      'category': 'minuman',
      'price': 8000,
      'status': 'tersedia',
      'photo_url': '',
    },
  ];
}

Widget _buildScreen({
  required ApiService api,
  required MeeFoodProvider provider,
  AuthProvider? auth,
  FutureOr<void> Function(MeeFoodOrder)? onOrderCreated,
  VoidCallback? onOpenRiwayat,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: KeranjangMeeFoodScreen(
        onOrderCreated: onOrderCreated ?? (_) {},
        onOpenRiwayat: onOpenRiwayat ?? () {},
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  testWidgets('renders KeranjangMeeFoodScreen at 360px, edits qty, and handles empty cart', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.utc(2026, 12, 30, 5, 0);
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({'data': [_bookingRow(id: '1', now: now)]}),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': _sampleMenus()}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();
    provider.selectMenu('101');
    provider.selectMenu('102');

    await tester.pumpWidget(_buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Keranjang MeeFood'), findsOneWidget);
    expect(find.text('Individual Desk A • A3'), findsOneWidget);
    expect(find.text('Daftar Pesanan (2 menu)'), findsOneWidget);
    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.text('Es Teh'), findsOneWidget);
    expect(find.text('Rp 33.000'), findsNWidgets(2));

    // Pesan Sekarang disabled before choosing payment method
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('submit-meefood-order-button')),
          )
          .onPressed,
      isNull,
    );

    // Increase Nasi Goreng qty -> subtotal updates
    await _tapVisible(tester, find.byKey(const Key('inc-cart-101')));
    await tester.pump();
    expect(find.text('Rp 58.000'), findsNWidgets(2));

    // Remove Es Teh by decreasing from 1
    await _tapVisible(tester, find.byKey(const Key('dec-cart-102')));
    await tester.pump();
    expect(find.text('Es Teh'), findsNothing);
    expect(find.text('Rp 50.000'), findsNWidgets(3));

    // Removing last item shows empty cart state
    await _tapVisible(tester, find.byKey(const Key('dec-cart-101')));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('dec-cart-101')));
    await tester.pump();

    expect(find.text('Keranjang masih kosong'), findsOneWidget);
    expect(find.text('Kembali ke Menu'), findsOneWidget);
  });

  testWidgets('submits POST /meefood/orders once, prevents double tap, and forwards order', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    final postCompleter = Completer<http.Response>();

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({'data': [_bookingRow(id: '1', now: now)]}),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': _sampleMenus()}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        return postCompleter.future;
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();
    provider.selectMenu('101');
    provider.increaseMenu('101');

    MeeFoodOrder? createdOrder;
    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        onOrderCreated: (order) => createdOrder = order,
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('meefood-method-QRIS')));
    await tester.pump();

    final submitBtn = find.byKey(const Key('submit-meefood-order-button'));
    expect(tester.widget<FilledButton>(submitBtn).onPressed, isNotNull);

    // Double tap Pesan Sekarang while request is pending
    await _tapVisible(tester, submitBtn);
    await tester.pump();
    await tester.tap(submitBtn);
    await tester.pump();

    expect(client.countPath('/meefood/orders', method: 'POST'), 1);
    expect(find.text('Memproses...'), findsOneWidget);
    expect(tester.widget<FilledButton>(submitBtn).onPressed, isNull);

    postCompleter.complete(
      http.Response(
        jsonEncode({
          'data': {
            'id': 'MF-2026-01',
            'pesananId': '12',
            'bookingId': '1',
            'transaksiId': '90',
            'transactionCode': 'TR-9001',
            'midtransOrderId': 'TR-9001',
            'namaPemesan': 'Wandy',
            'meja': 'A3',
            'items': [
              {'menuId': '101', 'nama': 'Nasi Goreng', 'harga': 25000, 'jumlah': 2},
            ],
            'total': 50000,
            'metodePembayaran': 'QRIS',
            'status': 'Menunggu Pembayaran',
            'paymentStatus': 'menunggu_pembayaran',
            'expiresAt': now.add(const Duration(minutes: 10)).toIso8601String(),
            'qrString': 'qris-data',
          },
        }),
        201,
      ),
    );
    await tester.pumpAndSettle();

    expect(createdOrder?.id, 'MF-2026-01');
    expect(provider.cart, isEmpty);
    expect(
      client.requests.firstWhere((r) => r.method == 'POST').body,
      {
        'bookingId': '1',
        'metodePembayaran': 'QRIS',
        'items': [
          {'menuId': '101', 'jumlah': 2},
        ],
      },
    );
  });

  testWidgets('on timeout or 5xx/Midtrans failure: no auto-retry, keeps cart, reloads history, prompts Cek Riwayat', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    var postMode = 'timeout';

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({'data': [_bookingRow(id: '1', now: now)]}),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': _sampleMenus()}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        if (postMode == 'timeout') {
          throw TimeoutException('Request timeout');
        }
        return http.Response(
          jsonEncode({
            'message': 'Gagal membuat QRIS Midtrans',
            'code': 'MIDTRANS_CHARGE_FAILED',
          }),
          502,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();
    provider.selectMenu('101');
    provider.setMetodePembayaran('QRIS');

    var historyOpened = 0;
    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        onOpenRiwayat: () => historyOpened++,
      ),
    );
    await tester.pumpAndSettle();

    // 1. Timeout -> single POST, cart preserved, GET /meefood/orders reloaded, Cek Riwayat shown
    await _tapVisible(
      tester,
      find.byKey(const Key('submit-meefood-order-button')),
    );
    await tester.pumpAndSettle();

    expect(client.countPath('/meefood/orders', method: 'POST'), 1);
    expect(client.countPath('/meefood/orders', method: 'GET'), 2);
    expect(provider.cart['101'], 1);
    expect(find.text('Nasi Goreng'), findsOneWidget);
    expect(find.textContaining('cek Riwayat'), findsOneWidget);
    expect(
      find.byKey(const Key('check-history-after-error-button')),
      findsOneWidget,
    );

    await _tapVisible(
      tester,
      find.byKey(const Key('check-history-after-error-button')),
    );
    await tester.pump();
    expect(historyOpened, 1);

    // 2. Manual retry returns 502 MIDTRANS_CHARGE_FAILED -> still no auto-retry, cart kept
    postMode = '502';
    await _tapVisible(
      tester,
      find.byKey(const Key('submit-meefood-order-button')),
    );
    await tester.pumpAndSettle();

    expect(client.countPath('/meefood/orders', method: 'POST'), 2);
    expect(client.countPath('/meefood/orders', method: 'GET'), 3);
    expect(provider.cart['101'], 1);
    expect(find.textContaining('Gagal membuat QRIS Midtrans'), findsOneWidget);
    expect(
      find.byKey(const Key('check-history-after-error-button')),
      findsOneWidget,
    );
  });

  testWidgets('returns to LoginScreen when SessionRejectedException occurs during submit', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    var allowRefresh = false;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        if (allowRefresh) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': '1',
                'name': 'Wandy',
                'email': 'wandy@example.com',
                'role': 'user',
              },
              'accessToken': 'access-baru',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'message': 'Sesi berakhir'}), 401);
      }
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({'data': [_bookingRow(id: '1', now: now)]}),
          200,
        );
      }
      if (request.url.path.endsWith('/transaksi/saya') ||
          request.url.path.endsWith('/ruangan')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': _sampleMenus()}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        return http.Response(jsonEncode({'message': 'Token kedaluwarsa'}), 401);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    allowRefresh = true;
    final auth = AuthProvider(apiService: api);
    await auth.restoreSession();
    allowRefresh = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiService>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: const MeethinkApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('MeeFood').last);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('add-menu-101')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('view-cart-button')));
    await tester.pumpAndSettle();

    expect(find.byType(KeranjangMeeFoodScreen), findsOneWidget);

    await _tapVisible(
      tester,
      find.byKey(const Key('meefood-method-Bayar di Kasir')),
    );
    await tester.pump();
    await _tapVisible(
      tester,
      find.byKey(const Key('submit-meefood-order-button')),
    );
    await tester.pumpAndSettle();

    expect(auth.status, AuthStatus.unauthenticated);
    expect(find.text('Selamat Datang!'), findsOneWidget);
  });

  testWidgets('navigates MainScreen MeeFood -> KeranjangMeeFoodScreen -> submits Bayar di Kasir', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        return http.Response(
          jsonEncode({
            'user': {
              'id': '1',
              'name': 'Wandy',
              'email': 'wandy@example.com',
              'role': 'user',
            },
            'accessToken': 'access-baru',
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({'data': [_bookingRow(id: '1', now: now)]}),
          200,
        );
      }
      if (request.url.path.endsWith('/transaksi/saya') ||
          request.url.path.endsWith('/ruangan')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': _sampleMenus()}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/meefood/orders') && request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'data': {
              'id': 'MF-KASIR-1',
              'pesananId': '20',
              'bookingId': '1',
              'transaksiId': '21',
              'transactionCode': 'TR-21',
              'midtransOrderId': 'TR-21',
              'namaPemesan': 'Wandy',
              'meja': 'A3',
              'items': [
                {'menuId': '101', 'nama': 'Nasi Goreng', 'harga': 25000, 'jumlah': 1},
              ],
              'total': 25000,
              'metodePembayaran': 'Bayar di Kasir',
              'status': 'Menunggu Pembayaran',
              'paymentStatus': 'menunggu_pembayaran',
            },
          }),
          201,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    final auth = AuthProvider(apiService: api);
    await auth.restoreSession();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiService>.value(value: api),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.theme,
          home: const MainScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('MeeFood').last);
    await tester.pumpAndSettle();
    expect(find.byType(MeeFoodScreen), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('add-menu-101')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('view-cart-button')));
    await tester.pumpAndSettle();

    expect(find.byType(KeranjangMeeFoodScreen), findsOneWidget);

    await _tapVisible(
      tester,
      find.byKey(const Key('meefood-method-Bayar di Kasir')),
    );
    await tester.pump();
    await _tapVisible(
      tester,
      find.byKey(const Key('submit-meefood-order-button')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KeranjangMeeFoodScreen), findsNothing);
    expect(find.byType(PembayaranMeeFoodScreen), findsOneWidget);
    expect(find.text('MF-KASIR-1'), findsOneWidget);
    expect(find.text('Bayar di Kasir'), findsOneWidget);

    await _tapVisible(
      tester,
      find.byKey(const Key('selesai-pembayaran-button')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PembayaranMeeFoodScreen), findsNothing);
    expect(find.byType(MeeFoodScreen), findsOneWidget);
  });
}
