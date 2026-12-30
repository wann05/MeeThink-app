import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/main.dart';
import 'package:mobile/models/ruangan.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/ruangan/detail_pesanan_screen.dart';
import 'package:mobile/screens/ruangan/metode_pembayaran_screen.dart';
import 'package:mobile/screens/ruangan/tinjauan_pesanan_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<({String method, Uri url, Map<String, dynamic>? body})> requests =
      [];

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

Map<String, dynamic> _roomJson({
  String id = '7',
  String name = 'Ruang Individual A',
  String jenisId = '1',
  String jenisName = 'Individual Desk',
  int capacity = 43,
  int price = 60000,
}) {
  return {
    'id': id,
    'name': name,
    'caption': 'Ruang nyaman untuk fokus',
    'description': 'Dilengkapi meja ergonomis.',
    'capacity_max': capacity,
    'price_per_hour': price,
    'status': 'tersedia',
    'category_id': '1',
    'category_name': 'Fokus',
    'jenis_id': jenisId,
    'jenis_name': jenisName,
    'fasilitas': [
      {'id': '1', 'name': 'Free Wi-Fi', 'icon': 'wifi'},
    ],
    'photos': const [],
    'aturan_penggunaan': [
      {'id': '1', 'aturan': 'Jaga ketenangan', 'jenis_id': jenisId},
    ],
  };
}

Ruangan _sampleRoom({
  String id = '7',
  String name = 'Ruang Individual A',
  String jenisId = '1',
  String jenisName = 'Individual Desk',
  int capacity = 43,
  int price = 60000,
}) {
  return Ruangan.fromApi(
    _roomJson(
      id: id,
      name: name,
      jenisId: jenisId,
      jenisName: jenisName,
      capacity: capacity,
      price: price,
    ),
  );
}

DetailPesananResult _samplePesanan({
  Ruangan? room,
  String date = '2026-12-30',
  String startTime = '11:00',
  String endTime = '13:00',
  int duration = 2,
  String selectedSeat = 'A3',
  int total = 120000,
}) {
  return DetailPesananResult(
    room: room ?? _sampleRoom(),
    date: date,
    startTime: startTime,
    endTime: endTime,
    duration: duration,
    selectedSeat: selectedSeat,
    total: total,
  );
}

ApiService _makeApi(_FakeClient client, {bool seededSession = true}) {
  FlutterSecureStorage.setMockInitialValues(
    seededSession
        ? {
            ApiService.accessTokenKey: 'access-token',
            ApiService.refreshTokenKey: 'refresh-token',
            ApiService.userKey: jsonEncode({
              'id': '1',
              'name': 'Wandy',
              'email': 'wandy@example.com',
              'role': 'user',
            }),
          }
        : <String, String>{},
  );
  return ApiService(storage: const FlutterSecureStorage(), client: client);
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  testWidgets('renders TinjauanPesananScreen at 360px for individual and group rooms', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final client = _FakeClient((_) async => http.Response('{}', 200));
    final api = _makeApi(client);

    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: TinjauanPesananScreen(
            pesanan: _samplePesanan(),
            onLanjutkan: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(LangkahPemesanan), findsOneWidget);
    expect(find.text('Tinjauan Pesanan'), findsOneWidget);
    expect(find.text('Ringkasan Reservasi'), findsOneWidget);
    expect(find.text('Ruang Individual A'), findsOneWidget);
    expect(find.text('Individual Desk'), findsNWidgets(2));
    expect(find.text('Nomor meja'), findsOneWidget);
    expect(find.text('A3'), findsOneWidget);
    expect(find.text('30 Desember 2026'), findsOneWidget);
    expect(find.text('11.00 - 13.00'), findsOneWidget);
    expect(find.text('2 jam'), findsOneWidget);
    expect(find.text('Rincian Harga'), findsOneWidget);
    expect(find.text('Rp 120.000'), findsNWidgets(2));
    expect(find.text('Rp 0'), findsOneWidget);
    expect(find.text('Pilih Metode Bayar'), findsNWidgets(2));
    expect(
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
      findsOneWidget,
    );

    // Group room uses label "Kode ruangan"
    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: TinjauanPesananScreen(
            pesanan: _samplePesanan(
              room: _sampleRoom(
                id: '8',
                name: 'Ruang Study B',
                jenisId: '2',
                jenisName: 'Study Room',
                capacity: 4,
              ),
              selectedSeat: 'SR02',
            ),
            onLanjutkan: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Kode ruangan'), findsOneWidget);
    expect(find.text('SR02'), findsOneWidget);
  });

  testWidgets('submits POST /reservasi and forwards booking result with anti-double tap', (
    WidgetTester tester,
  ) async {
    final completer = Completer<http.Response>();
    final client = _FakeClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, endsWith('/reservasi'));
      expect(request.headers['authorization'], 'Bearer access-token');
      return completer.future;
    });
    final api = _makeApi(client);
    TinjauanPesananResult? forwarded;

    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: TinjauanPesananScreen(
            pesanan: _samplePesanan(),
            onLanjutkan: (result) => forwarded = result,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byType(FilledButton));
    await tester.pump();
    // Second tap while request is in flight must be ignored
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(find.text('Menyimpan...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(client.requests.length, 1);
    expect(client.requests.first.body, {
      'ruanganId': '7',
      'date': '2026-12-30',
      'startTime': '11:00',
      'endTime': '13:00',
      'unitCode': 'A3',
    });

    completer.complete(
      http.Response(
        jsonEncode({
          'message': 'Booking berhasil disimpan',
          'data': {
            'id': '42',
            'bookingCode': 'BK-1234567',
            'ruanganId': '7',
            'nomorUnit': 'A3',
            'ticketStatus': 'pending',
          },
        }),
        201,
      ),
    );
    await tester.pumpAndSettle();

    expect(forwarded, isNotNull);
    expect(forwarded!.bookingId, '42');
    expect(forwarded!.bookingCode, 'BK-1234567');
    expect(forwarded!.selectedSeat, 'A3');
    expect(forwarded!.total, 120000);
  });

  testWidgets('shows backend error banner on conflict and allows retry', (
    WidgetTester tester,
  ) async {
    var attempts = 0;
    final client = _FakeClient((request) async {
      attempts++;
      if (attempts == 1) {
        return http.Response(
          jsonEncode({
            'message': 'Unit sudah dibooking pada waktu tersebut',
            'code': 'UNIT_BOOKED',
          }),
          409,
        );
      }
      return http.Response(
        jsonEncode({
          'data': {'id': '99', 'bookingCode': 'BK-9999999'},
        }),
        201,
      );
    });
    final api = _makeApi(client);
    TinjauanPesananResult? forwarded;

    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: MaterialApp(
          theme: AppTheme.theme,
          home: TinjauanPesananScreen(
            pesanan: _samplePesanan(),
            onLanjutkan: (result) => forwarded = result,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(
      find.text('Unit sudah dibooking pada waktu tersebut'),
      findsOneWidget,
    );
    expect(forwarded, isNull);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    // Retry creates booking
    await _tapVisible(tester, find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(forwarded?.bookingId, '99');
  });

  testWidgets('creates booking once even if user returns and presses again on same order', (
    WidgetTester tester,
  ) async {
    var postCount = 0;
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
      if (request.url.path.endsWith('/reservasi') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/ruangan')) {
        return http.Response(jsonEncode({'data': [_roomJson()]}), 200);
      }
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({'data': {'occupiedUnitCodes': ['A1']}}),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/reservasi') && request.method == 'POST') {
        postCount++;
        return http.Response(
          jsonEncode({
            'data': {
              'id': 'booking-$postCount',
              'bookingCode': 'BK-000$postCount',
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

    // Navigate to Ruangan -> DetailRuangan -> DetailPesanan
    await tester.tap(find.text('Ruangan').last);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Ruang Individual A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesan Sekarang'));
    await tester.pumpAndSettle();

    // Select A3 and open TinjauanPesananScreen
    await _tapVisible(tester, find.text('A3'));
    await tester.pump();
    await _tapVisible(tester, find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.byType(TinjauanPesananScreen), findsOneWidget);

    // 1st submit -> creates booking-1 and opens MetodePembayaranScreen
    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
    );
    await tester.pumpAndSettle();
    expect(postCount, 1);
    expect(find.byType(MetodePembayaranScreen), findsOneWidget);

    // Go back to Tinjauan and press again -> still 1 POST
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(TinjauanPesananScreen), findsOneWidget);

    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
    );
    await tester.pumpAndSettle();
    expect(postCount, 1);
    expect(find.byType(MetodePembayaranScreen), findsOneWidget);

    // Go back to DetailPesananScreen, keep SAME order, return to Tinjauan and press again -> STILL 1 POST!
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(DetailPesananScreen), findsOneWidget);

    await _tapVisible(tester, find.text('Lanjutkan'));
    await tester.pumpAndSettle();
    expect(find.byType(TinjauanPesananScreen), findsOneWidget);

    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
    );
    await tester.pumpAndSettle();
    expect(postCount, 1);
    expect(find.byType(MetodePembayaranScreen), findsOneWidget);

    // Go back to DetailPesananScreen, CHANGE seat to B1 -> different order -> creates booking-2!
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('B1'));
    await tester.pump();
    await _tapVisible(tester, find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
    );
    await tester.pumpAndSettle();
    expect(postCount, 2);
    expect(find.byType(MetodePembayaranScreen), findsOneWidget);
  });

  testWidgets('returns to LoginScreen when SessionRejectedException occurs', (
    WidgetTester tester,
  ) async {
    var allowRefresh = false;
    final sessionClient = _FakeClient((request) async {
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
      if (request.url.path.endsWith('/reservasi') && request.method == 'GET') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/ruangan')) {
        return http.Response(jsonEncode({'data': [_roomJson()]}), 200);
      }
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({'data': {'occupiedUnitCodes': []}}),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/reservasi') && request.method == 'POST') {
        return http.Response(jsonEncode({'message': 'Token kedaluwarsa'}), 401);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final sessionApi = _makeApi(sessionClient);
    allowRefresh = true;
    final sessionAuth = AuthProvider(apiService: sessionApi);
    await sessionAuth.restoreSession();
    allowRefresh = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiService>.value(value: sessionApi),
          ChangeNotifierProvider<AuthProvider>.value(value: sessionAuth),
        ],
        child: const MeethinkApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ruangan').last);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('Ruang Individual A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pesan Sekarang'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('A3'));
    await tester.pump();
    await _tapVisible(tester, find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    expect(find.byType(TinjauanPesananScreen), findsOneWidget);

    await _tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Pilih Metode Bayar'),
    );
    await tester.pumpAndSettle();

    expect(sessionAuth.status, AuthStatus.unauthenticated);
    expect(find.text('Selamat Datang!'), findsOneWidget);
  });
}
