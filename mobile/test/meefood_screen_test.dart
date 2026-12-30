import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/meefood_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/meefood/meefood_screen.dart';
import 'package:mobile/screens/ruangan/ruangan_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  int menuCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('/menu')) menuCount++;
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
  String ticketStatus = 'check_in',
  String paymentStatus = 'berhasil',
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
}) {
  return {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'status': status,
    'photo_url': '',
  };
}

Widget _buildScreen({
  required ApiService api,
  required MeeFoodProvider provider,
  VoidCallback? onSwitchToRuangan,
  VoidCallback? onOpenRiwayat,
  VoidCallback? onOpenKeranjang,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: Scaffold(
        backgroundColor: AppColors.thinPurple,
        body: SafeArea(
          child: MeeFoodScreen(
            onSwitchToRuangan: onSwitchToRuangan ?? () {},
            onOpenRiwayat: onOpenRiwayat ?? () {},
            onOpenKeranjang: onOpenKeranjang ?? () {},
          ),
        ),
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
  testWidgets('renders MeeFoodScreen at 360px, filters menus, updates cart, and opens actions', (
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
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Individual Desk A',
                desk: 'A3',
                startAt: now.subtract(const Duration(minutes: 30)),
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
            'data': [
              _menuRow(id: '101', name: 'Nasi Goreng Kampung', category: 'makanan', price: 25000),
              _menuRow(id: '102', name: 'Es Teh Manis', category: 'minuman', price: 8000),
              _menuRow(id: '103', name: 'Kopi Susu Gula Aren', category: 'minuman', price: 18000),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders')) {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 'MF-1',
                'metodePembayaran': 'QRIS',
                'paymentStatus': 'menunggu_pembayaran',
                'expiresAt': now.add(const Duration(minutes: 10)).toIso8601String(),
                'items': const [],
                'total': 25000,
              },
            ],
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();

    var riwayatTapped = false;
    var keranjangTapped = false;

    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        onOpenRiwayat: () => riwayatTapped = true,
        onOpenKeranjang: () => keranjangTapped = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('MeeFood'), findsOneWidget);
    expect(find.text('Individual Desk A'), findsOneWidget);
    expect(find.text('3 menu'), findsOneWidget);
    expect(find.text('Nasi Goreng Kampung'), findsOneWidget);
    expect(find.text('Es Teh Manis'), findsOneWidget);
    expect(find.byKey(const Key('view-cart-button')), findsNothing);

    // Filter by category Minuman
    await _tapVisible(tester, find.text('Minuman').first);
    await tester.pumpAndSettle();
    expect(find.text('2 menu'), findsOneWidget);
    expect(find.text('Nasi Goreng Kampung'), findsNothing);
    expect(find.text('Es Teh Manis'), findsOneWidget);

    // Filter back to Semua
    await _tapVisible(tester, find.text('Semua'));
    await tester.pumpAndSettle();
    expect(find.text('3 menu'), findsOneWidget);

    // Add item 101 and increment qty to 2
    await _tapVisible(tester, find.byKey(const Key('add-menu-101')));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('inc-menu-101')));
    await tester.pump();

    expect(find.text('1 item'), findsNothing);
    expect(find.text('2 item'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.byKey(const Key('view-cart-button')), findsOneWidget);

    // Tap Lihat Keranjang
    await tester.tap(find.byKey(const Key('view-cart-button')));
    await tester.pump();
    expect(keranjangTapped, isTrue);

    // Tap top-right Riwayat icon
    await _tapVisible(tester, find.byKey(const Key('meefood-history-button')));
    await tester.pump();
    expect(riwayatTapped, isTrue);
  });

  testWidgets('switches active ticket via bottom sheet and resets cart', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Ruang Dekat',
                desk: 'A3',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
              _bookingRow(
                id: '2',
                roomName: 'Study Room B',
                desk: 'SR02',
                ticketStatus: 'belum_check_in',
                startAt: now.add(const Duration(hours: 3)),
                endAt: now.add(const Duration(hours: 5)),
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
      if (request.url.path.endsWith('/meefood/orders')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();

    await tester.pumpWidget(_buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Ruang Dekat'), findsOneWidget);
    expect(find.text('Ganti'), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('add-menu-101')));
    await tester.pump();
    expect(find.byKey(const Key('view-cart-button')), findsOneWidget);

    // Open ticket picker sheet and switch to Study Room B
    await tester.tap(find.byKey(const Key('ticket-selector-card')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Tiket Aktif'), findsOneWidget);

    await tester.tap(find.text('Study Room B'));
    await tester.pumpAndSettle();

    expect(provider.selectedTicket?.id, '2');
    expect(find.text('Study Room B'), findsOneWidget);
    expect(find.byKey(const Key('view-cart-button')), findsNothing);
  });

  testWidgets('shows empty active ticket state and still keeps history accessible', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi') ||
          request.url.path.endsWith('/menu') ||
          request.url.path.endsWith('/meefood/orders')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api);
    await provider.load();

    var switchedToRuangan = false;
    var openedRiwayat = false;

    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        onSwitchToRuangan: () => switchedToRuangan = true,
        onOpenRiwayat: () => openedRiwayat = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);
    expect(find.text('Pesan ruangan'), findsOneWidget);

    await tester.tap(find.text('Pesan ruangan'));
    await tester.pump();
    expect(switchedToRuangan, isTrue);

    await tester.tap(find.byKey(const Key('meefood-history-button')));
    await tester.pump();
    expect(openedRiwayat, isTrue);
  });

  testWidgets('shows error state and retries, plus search empty reset', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 5, 0);
    var failMenu = true;
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _bookingRow(
                id: '1',
                roomName: 'Ruang A',
                desk: 'A1',
                startAt: now,
                endAt: now.add(const Duration(hours: 2)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/menu')) {
        if (failMenu) {
          return http.Response(jsonEncode({'message': 'Server error'}), 500);
        }
        return http.Response(
          jsonEncode({
            'data': [_menuRow(id: '101', name: 'Nasi Goreng', price: 25000)],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/meefood/orders')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api, nowProvider: () => now);
    await provider.load();

    await tester.pumpWidget(_buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Server error'), findsOneWidget);
    failMenu = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Nasi Goreng'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bakso');
    await tester.pumpAndSettle();
    expect(find.text('Menu tidak ditemukan'), findsOneWidget);

    await _tapVisible(tester, find.text('Reset filter'));
    await tester.pumpAndSettle();
    expect(find.text('Nasi Goreng'), findsOneWidget);
  });

  testWidgets('MainScreen tab 2 loads MeeFoodScreen and routes Pesan ruangan to tab 1', (
    WidgetTester tester,
  ) async {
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
      if (request.url.path.endsWith('/reservasi') ||
          request.url.path.endsWith('/transaksi/saya') ||
          request.url.path.endsWith('/ruangan') ||
          request.url.path.endsWith('/menu') ||
          request.url.path.endsWith('/meefood/orders')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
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

    // Opening MeeFood tab lazily loads menu & shows MeeFoodScreen
    expect(client.menuCount, 0);
    await tester.tap(find.text('MeeFood').last);
    await tester.pumpAndSettle();

    expect(client.menuCount, 1);
    expect(find.byType(MeeFoodScreen), findsOneWidget);
    expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);

    await tester.tap(find.text('Pesan ruangan'));
    await tester.pumpAndSettle();
    expect(find.byType(RuanganScreen), findsOneWidget);
  });
}
