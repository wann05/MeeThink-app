import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/main.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/beranda_provider.dart';
import 'package:mobile/screens/beranda/beranda_screen.dart';
import 'package:mobile/services/api_service.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler, {http.Response Function()? refreshResponder})
      : _refreshResponder = refreshResponder;

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final http.Response Function()? _refreshResponder;
  int refreshCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    http.Response response;
    if (request.url.path.endsWith('/auth/refresh')) {
      refreshCount++;
      response = _refreshResponder != null
          ? _refreshResponder()
          : _refreshResponse();
    } else {
      response = await _handler(request);
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

Map<String, dynamic> _booking({
  required String code,
  required String room,
  required String paymentStatus,
  String ticketStatus = 'belum_check_in',
  String qrToken = '',
  int daysAhead = 1,
  int startHour = 9,
}) {
  final start = DateTime.now().add(Duration(days: daysAhead));
  final startAt = DateTime(start.year, start.month, start.day, startHour);
  final endAt = startAt.add(const Duration(hours: 2));
  return {
    'id': code.hashCode,
    'bookingCode': code,
    'roomName': room,
    'nomorUnit': 'Kursi 2',
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'ticketStatus': ticketStatus,
    'paymentStatus': paymentStatus,
    'qrToken': qrToken,
    'createdAt': DateTime.now().toIso8601String(),
    'expiresAt': DateTime.now().add(const Duration(days: 2)).toIso8601String(),
  };
}

Map<String, dynamic> _transaksi({
  required String id,
  required String status,
  String jenis = 'Booking Ruangan',
}) {
  return {
    'id': id,
    'jenis': jenis,
    'tanggal': DateTime.now().toIso8601String(),
    'metode': 'GoPay',
    'status': status,
    'total': 50000,
  };
}

http.Response _refreshResponse({
  String accessToken = 'access-baru',
  String refreshCookie = 'refresh-baru',
}) {
  return http.Response(
    jsonEncode({
      'message': 'Sesi diperbarui',
      'user': {
        'id': '1',
        'name': 'Wandy',
        'email': 'wandy@example.com',
        'role': 'user',
      },
      'accessToken': accessToken,
    }),
    200,
    headers: {
      'set-cookie': 'meethink_refresh=$refreshCookie; Path=/api/auth',
    },
  );
}

void _seedSession(Map<String, String> storage) {
  FlutterSecureStorage.setMockInitialValues(storage);
  storage[ApiService.accessTokenKey] = 'access-token';
  storage[ApiService.refreshTokenKey] = 'refresh-token';
  storage[ApiService.userKey] = jsonEncode({
    'id': '1',
    'name': 'Wandy',
    'email': 'wandy@example.com',
    'role': 'user',
  });
}

void main() {
  late Map<String, String> storage;
  late _FakeClient client;
  late ApiService api;
  late AuthProvider auth;
  late BerandaProvider beranda;

  setUp(() {
    storage = <String, String>{};
    _seedSession(storage);
    client = _FakeClient((request) async {
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    beranda = BerandaProvider(api: api);
  });

  Widget buildBeranda() {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<BerandaProvider>.value(value: beranda),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: BerandaScreen(
            onSwitchTab: (_) {},
            onComingSoon: () {},
          ),
        ),
      ),
    );
  }

  test('maps dashboard data like web and picks nearest active ticket', () async {
    client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _booking(
                code: 'BKG-3',
                room: 'Ruang Jauh',
                paymentStatus: 'berhasil',
                daysAhead: 3,
              ),
              _booking(
                code: 'BKG-PENDING',
                room: 'Ruang Pending',
                paymentStatus: 'menunggu_pembayaran',
                daysAhead: 2,
              ),
              _booking(
                code: 'BKG-1',
                room: 'Ruang Terdekat',
                paymentStatus: 'berhasil',
                qrToken: 'QR-1',
                daysAhead: 1,
              ),
              _booking(
                code: 'BKG-SELESAI',
                room: 'Ruang Selesai',
                paymentStatus: 'berhasil',
                ticketStatus: 'selesai',
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(
          jsonEncode({
            'data': [
              for (var i = 1; i <= 6; i++)
                _transaksi(
                  id: 'TRX-00$i',
                  status: i == 2 ? 'Menunggu Pembayaran' : 'Berhasil',
                  jenis: i.isOdd ? 'Booking Ruangan' : 'Mee Food',
                ),
            ],
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    beranda = BerandaProvider(api: api);

    await beranda.load();

    expect(beranda.status, BerandaStatus.ready);
    expect(beranda.tiketUtama?.id, 'BKG-1');
    expect(beranda.tiketUtama?.status, 'Belum check-in');
    expect(beranda.activeBookings.map((b) => b.id), [
      'BKG-1',
      'BKG-PENDING',
      'BKG-3',
    ]);
    expect(beranda.bookingLainnya.map((b) => b.id), [
      'BKG-PENDING',
      'BKG-3',
    ]);
    expect(beranda.totalBooking, 4);
    expect(beranda.bookingAktif, 3);
    expect(beranda.belumBayar, 1);
    expect(beranda.transaksiTerbaru.length, 5);
    expect(beranda.transaksiTerbaru.first.id, 'TRX-001');
  });

  testWidgets('renders full Beranda at 360px and opens QR sheet', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              _booking(
                code: 'BKG-1',
                room: 'Ruang Individual A',
                paymentStatus: 'berhasil',
                qrToken: 'QR-1',
              ),
              _booking(
                code: 'BKG-2',
                room: 'Ruang Meeting B',
                paymentStatus: 'menunggu_pembayaran',
                daysAhead: 2,
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(
          jsonEncode({
            'data': [
              _transaksi(id: 'TRX-001', status: 'Berhasil'),
            ],
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    beranda = BerandaProvider(api: api);
    await auth.restoreSession();
    await beranda.load();

    await tester.pumpWidget(buildBeranda());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Selamat'), findsOneWidget);
    expect(find.text('Ruang Individual A'), findsOneWidget);
    expect(find.text('Booking lainnya'), findsOneWidget);
    expect(find.text('Ruang Meeting B'), findsOneWidget);
    expect(find.text('Menunggu pembayaran'), findsOneWidget);
    expect(find.text('Transaksi terbaru'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.text('TRX-001'), findsOneWidget);
    expect(find.text('Total'), findsAtLeastNWidgets(1));
    expect(find.text('Belum bayar'), findsOneWidget);

    await tester.tap(find.byTooltip('Tampilkan QR Code').first);
    await tester.pumpAndSettle();

    expect(find.text('QR Code'), findsOneWidget);
    expect(find.text('BKG-1'), findsOneWidget);
  });

  testWidgets('shows empty ticket and transaction states', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi') ||
          request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    beranda = BerandaProvider(api: api);
    await auth.restoreSession();
    await beranda.load();

    await tester.pumpWidget(buildBeranda());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);
    expect(find.text('Pesan ruangan'), findsOneWidget);
    expect(find.text('Belum ada transaksi.'), findsOneWidget);
    expect(find.text('Booking lainnya'), findsNothing);
  });

  testWidgets('shows error and retries', (WidgetTester tester) async {
    var attempts = 0;
    client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi') ||
          request.url.path.endsWith('/transaksi/saya')) {
        attempts++;
        if (attempts <= 2) {
          return http.Response(jsonEncode({'message': 'Server error'}), 500);
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    beranda = BerandaProvider(api: api);
    await auth.restoreSession();
    await beranda.load();

    await tester.pumpWidget(buildBeranda());
    await tester.pumpAndSettle();

    expect(find.text('Server error'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);
  });

  testWidgets('single-flight refresh rotates cookie and keeps session', (
    WidgetTester tester,
  ) async {
    client = _FakeClient(
      (request) async {
        if (request.url.path.endsWith('/reservasi') ||
            request.url.path.endsWith('/transaksi/saya')) {
          if (request.headers['authorization'] != 'Bearer access-final') {
            return http.Response(
              jsonEncode({'message': 'Sesi tidak valid'}),
              401,
            );
          }
          return http.Response(jsonEncode({'data': []}), 200);
        }
        throw StateError('Unexpected request: ${request.url}');
      },
      refreshResponder: () => _refreshResponse(
        accessToken: 'access-final',
        refreshCookie: 'refresh-final',
      ),
    );
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    beranda = BerandaProvider(api: api);
    await auth.restoreSession();
    await const FlutterSecureStorage()
        .write(key: ApiService.accessTokenKey, value: 'access-lama');
    final countBefore = client.refreshCount;

    await Future.wait([beranda.load(), beranda.load()]);

    expect(client.refreshCount - countBefore, 1);
    expect(storage[ApiService.refreshTokenKey], 'refresh-final');
    expect(storage[ApiService.accessTokenKey], 'access-final');
    expect(storage[ApiService.userKey], contains('Wandy'));
  });

  testWidgets('Profil logout calls backend and clears storage', (
    WidgetTester tester,
  ) async {
    var logoutCalled = false;
    client = _FakeClient((request) async {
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
          request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/auth/me')) {
        return http.Response(
          jsonEncode({
            'id': '1',
            'name': 'Wandy',
            'email': 'wandy@example.com',
            'phone': '08123456789',
            'profilePicture': 'http://example.com/foto.jpg',
            'joinedAt': '2023-01-15T10:30:00Z',
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/auth/logout')) {
        logoutCalled = true;
        return http.Response('{"message":"Logout berhasil"}', 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    api = ApiService(storage: const FlutterSecureStorage(), client: client);
    auth = AuthProvider(apiService: api);
    await auth.restoreSession();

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

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    // After navigating to Profil, AppBar should show 'Profil Saya'
    expect(find.text('Profil Saya'), findsOneWidget);

    await tester.ensureVisible(find.text('Keluar'));
    await tester.pump();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(find.text('Keluar dari Akun?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-logout-button')));
    await tester.pumpAndSettle();

    // Verify logout was triggered via fake client /auth/logout endpoint
    expect(logoutCalled, isTrue);
    expect(storage, isEmpty);
    expect(find.text('Selamat Datang!'), findsOneWidget);
  });
}
