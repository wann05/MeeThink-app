import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mobile/models/meefood.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/meefood_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/meefood/keranjang_meefood_screen.dart';
import 'package:mobile/screens/meefood/pembayaran_meefood_screen.dart';
import 'package:mobile/screens/meefood/riwayat_meefood_screen.dart';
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

MeeFoodOrder _qrisOrder({
  String id = 'MF-QR-1',
  String midtransOrderId = 'TR-QR-1',
  required DateTime expiresAt,
  String paymentStatus = 'menunggu_pembayaran',
  String qrUrl = 'https://api.sandbox.midtrans.com/v2/qris/TR-QR-1/qr-code',
  String qrString = '00020101021226620014COM.GO-JEK.WWW',
}) {
  return MeeFoodOrder.fromApi({
    'id': id,
    'pesananId': '10',
    'bookingId': '1',
    'transaksiId': '11',
    'transactionCode': midtransOrderId,
    'midtransOrderId': midtransOrderId,
    'namaPemesan': 'Wandy',
    'meja': 'A3',
    'items': [
      {'menuId': '101', 'nama': 'Nasi Goreng', 'harga': 25000, 'jumlah': 1},
      {'menuId': '102', 'nama': 'Es Teh', 'harga': 8000, 'jumlah': 1},
    ],
    'total': 33000,
    'metodePembayaran': 'QRIS',
    'status': 'Menunggu Pembayaran',
    'paymentStatus': paymentStatus,
    'qrUrl': qrUrl,
    'qrString': qrString,
    'expiresAt': expiresAt.toIso8601String(),
  });
}

MeeFoodOrder _kasirOrder() {
  return MeeFoodOrder.fromApi({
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
      {'menuId': '102', 'nama': 'Es Teh', 'harga': 8000, 'jumlah': 1},
    ],
    'total': 33000,
    'metodePembayaran': 'Bayar di Kasir',
    'status': 'Menunggu Pembayaran',
    'paymentStatus': 'menunggu_pembayaran',
  });
}

Widget _buildScreen({
  required ApiService api,
  required MeeFoodOrder order,
  AuthProvider? auth,
  MeeFoodProvider? provider,
  DateTime Function()? nowProvider,
  bool? showDebugQrCopy,
  VoidCallback? onOpenRiwayat,
  VoidCallback? onFinish,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
      if (provider != null)
        ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: PembayaranMeeFoodScreen(
        order: order,
        api: api,
        nowProvider: nowProvider,
        showDebugQrCopy: showDebugQrCopy,
        onOpenRiwayat: onOpenRiwayat,
        onFinish: onFinish,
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
  testWidgets(
    'QRIS renders at 360px, hides Buka Pembayaran, shows Salin URL QR only in debug mode',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      String? copiedClipboard;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>?;
          copiedClipboard = args?['text']?.toString();
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final now = DateTime.utc(2026, 12, 30, 5, 0, 0);
      final expiresAt = now.add(const Duration(minutes: 9, seconds: 45));

      _FakeClient makeClient() => _FakeClient((request) async {
            if (request.url.path.endsWith('/pembayaran/TR-QR-1/status')) {
              return http.Response(
                jsonEncode({
                  'data': {
                    'midtransOrderId': 'TR-QR-1',
                    'paymentStatus': 'menunggu_pembayaran',
                    'grossAmount': 33000,
                    'expiresAt': expiresAt.toIso8601String(),
                    'bookingId': null,
                    'ticketActive': false,
                  },
                }),
                200,
              );
            }
            throw StateError('Unexpected request: ${request.method} ${request.url}');
          });

      await tester.pumpWidget(
        _buildScreen(
          api: _makeApi(makeClient()),
          order: _qrisOrder(expiresAt: expiresAt),
          nowProvider: () => now,
          showDebugQrCopy: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran MeeFood'), findsOneWidget);
      expect(find.text('Selesaikan pembayaran sebelum'), findsOneWidget);
      expect(find.text('09'), findsOneWidget);
      expect(find.text('45'), findsOneWidget);
      expect(find.text('Pembayaran QRIS'), findsOneWidget);
      expect(find.text('Kode Pesanan: MF-QR-1'), findsOneWidget);
      expect(find.text('Rp 33.000'), findsOneWidget);
      expect(find.text('Buka Pembayaran'), findsNothing);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const Key('copy-qr-url-button')), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('copy-qr-url-button')));
      await tester.pump();
      expect(
        copiedClipboard,
        'https://api.sandbox.midtrans.com/v2/qris/TR-QR-1/qr-code',
      );

      // Unmount debug screen cleanly before testing release mode
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await tester.pumpWidget(
        _buildScreen(
          api: _makeApi(makeClient()),
          order: _qrisOrder(expiresAt: expiresAt),
          nowProvider: () => now,
          showDebugQrCopy: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const Key('copy-qr-url-button')), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets(
    'QRIS timer uses server expiresAt, switches to expired state without calling /cancel',
    (WidgetTester tester) async {
      var fakeNow = DateTime.utc(2026, 12, 30, 5, 0, 0);
      final expiresAt = fakeNow.add(const Duration(seconds: 3));
      var finishCalled = false;

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/pembayaran/TR-QR-EXP/status')) {
          final isExpired = !fakeNow.isBefore(expiresAt);
          return http.Response(
            jsonEncode({
              'data': {
                'midtransOrderId': 'TR-QR-EXP',
                'paymentStatus':
                    isExpired ? 'kadaluwarsa' : 'menunggu_pembayaran',
                'grossAmount': 33000,
                'expiresAt': expiresAt.toIso8601String(),
                'bookingId': null,
                'ticketActive': false,
              },
            }),
            200,
          );
        }
        throw StateError('Unexpected request: ${request.method} ${request.url}');
      });

      await tester.pumpWidget(
        _buildScreen(
          api: _makeApi(client),
          order: _qrisOrder(
            id: 'MF-QR-EXP',
            midtransOrderId: 'TR-QR-EXP',
            expiresAt: expiresAt,
          ),
          nowProvider: () => fakeNow,
          onFinish: () => finishCalled = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('03'), findsOneWidget);
      expect(find.text('Pesanan Kadaluwarsa'), findsNothing);

      fakeNow = fakeNow.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('01'), findsOneWidget);
      expect(client.countPath('/cancel', method: 'POST'), 0);

      fakeNow = fakeNow.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Pesanan Kadaluwarsa'), findsOneWidget);
      expect(find.text('Kadaluwarsa'), findsWidgets);
      expect(find.text('Selesaikan pembayaran sebelum'), findsNothing);
      expect(client.countPath('/cancel', method: 'POST'), 0);
      expect(
        client.countPath('/pembayaran/TR-QR-EXP/status', method: 'GET'),
        greaterThanOrEqualTo(1),
      );

      await _tapVisible(tester, find.byKey(const Key('kembali-menu-button')));
      await tester.pumpAndSettle();
      expect(finishCalled, isTrue);
    },
  );

  testWidgets(
    'QRIS polls every 5s, prevents double tap, stops in background/dispose, and clears cart when paid',
    (WidgetTester tester) async {
      var fakeNow = DateTime.utc(2026, 12, 30, 5, 0, 0);
      final expiresAt = fakeNow.add(const Duration(minutes: 10));
      var remoteStatus = 'menunggu_pembayaran';
      var finishCalled = false;
      Completer<http.Response>? holdNextStatus;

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
            jsonEncode({
              'data': [
                {
                  'id': '1',
                  'bookingCode': 'BK-1',
                  'roomName': 'Individual Desk A',
                  'nomorUnit': 'A3',
                  'ticketStatus': 'check_in',
                  'paymentStatus': 'berhasil',
                  'startAt': fakeNow.subtract(const Duration(minutes: 30)).toIso8601String(),
                  'endAt': fakeNow.add(const Duration(hours: 2)).toIso8601String(),
                  'qrToken': 'qr-1',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/menu')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': '101',
                  'name': 'Nasi Goreng',
                  'category': 'makanan',
                  'price': 25000,
                  'status': 'tersedia',
                  'photo_url': '',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/meefood/orders')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (request.url.path.endsWith('/pembayaran/TR-QR-LIFE/status')) {
          if (holdNextStatus != null) {
            final pending = holdNextStatus!;
            holdNextStatus = null;
            return pending.future;
          }
          return http.Response(
            jsonEncode({
              'data': {
                'midtransOrderId': 'TR-QR-LIFE',
                'paymentStatus': remoteStatus,
                'grossAmount': 33000,
                'expiresAt': expiresAt.toIso8601String(),
                'bookingId': null,
                'ticketActive': false,
              },
            }),
            200,
          );
        }
        throw StateError('Unexpected request: ${request.method} ${request.url}');
      });

      final api = _makeApi(client);
      final provider = MeeFoodProvider(api: api, nowProvider: () => fakeNow);
      await provider.load();
      provider.selectMenu('101');
      expect(provider.totalItemCount, 1);

      await tester.pumpWidget(
        _buildScreen(
          api: api,
          provider: provider,
          order: _qrisOrder(
            id: 'MF-QR-LIFE',
            midtransOrderId: 'TR-QR-LIFE',
            expiresAt: expiresAt,
          ),
          nowProvider: () => fakeNow,
          onFinish: () => finishCalled = true,
        ),
      );
      await tester.pumpAndSettle();

      // Init re-checked status once
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 1);

      // Advance 5s -> automatic poll fires
      fakeNow = fakeNow.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 2);

      // Hold status request while tapping check-status button twice -> single in-flight call
      final statusGate = Completer<http.Response>();
      holdNextStatus = statusGate;
      await _tapVisible(tester, find.byKey(const Key('check-status-button')));
      await tester.pump();
      expect(find.text('Mengecek...'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('check-status-button')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 3);

      statusGate.complete(
        http.Response(
          jsonEncode({
            'data': {
              'midtransOrderId': 'TR-QR-LIFE',
              'paymentStatus': 'menunggu_pembayaran',
              'grossAmount': 33000,
              'expiresAt': expiresAt.toIso8601String(),
              'bookingId': null,
              'ticketActive': false,
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Belum Dibayar'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      // Background lifecycle stops timer/polling
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      fakeNow = fakeNow.add(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 20));
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 3);

      // Resume -> immediate status re-check finds berhasil
      remoteStatus = 'berhasil';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 4);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);

      await tester.tap(find.text('Selesai').last);
      await tester.pumpAndSettle();
      expect(finishCalled, isTrue);
      expect(provider.totalItemCount, 0);

      // Dispose stops polling even if order stayed pending
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      remoteStatus = 'menunggu_pembayaran';
      await tester.pumpWidget(
        _buildScreen(
          api: api,
          order: _qrisOrder(
            id: 'MF-QR-LIFE',
            midtransOrderId: 'TR-QR-LIFE',
            expiresAt: expiresAt,
          ),
          nowProvider: () => fakeNow,
        ),
      );
      await tester.pumpAndSettle();
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 5);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      expect(client.countPath('/pembayaran/TR-QR-LIFE/status'), 5);
    },
  );

  testWidgets('401 MIDTRANS_* does NOT refresh, retry, or logout', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 5, 0, 0);
    final expiresAt = now.add(const Duration(minutes: 10));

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
      if (request.url.path.endsWith('/pembayaran/TR-QR-401/status')) {
        return http.Response(
          jsonEncode({
            'message': 'Kredensial Midtrans ditolak',
            'code': 'MIDTRANS_STATUS_FAILED',
          }),
          401,
        );
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    final auth = AuthProvider(apiService: api);
    await auth.restoreSession();
    final refreshesBefore = client.countPath('/auth/refresh');

    await tester.pumpWidget(
      _buildScreen(
        api: api,
        auth: auth,
        order: _qrisOrder(
          id: 'MF-QR-401',
          midtransOrderId: 'TR-QR-401',
          expiresAt: expiresAt,
        ),
        nowProvider: () => now,
      ),
    );
    await tester.pumpAndSettle();

    expect(client.countPath('/auth/refresh'), refreshesBefore);
    expect(client.countPath('/pembayaran/TR-QR-401/status'), 1);
    expect(find.text('Kredensial Midtrans ditolak'), findsOneWidget);
    expect(auth.status, AuthStatus.authenticated);

    await _tapVisible(tester, find.byKey(const Key('check-status-button')));
    await tester.pumpAndSettle();

    expect(client.countPath('/auth/refresh'), refreshesBefore);
    expect(client.countPath('/pembayaran/TR-QR-401/status'), 2);
    expect(find.text('Gagal Mengecek Status'), findsOneWidget);
    expect(auth.status, AuthStatus.authenticated);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'Bayar di Kasir renders confirmation without timer or polling and handles actions',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var riwayatCalled = false;
      var finishCalled = false;
      final client = _FakeClient(
        (request) async =>
            throw StateError('Unexpected request: ${request.method} ${request.url}'),
      );

      await tester.pumpWidget(
        _buildScreen(
          api: _makeApi(client),
          order: _kasirOrder(),
          onOpenRiwayat: () => riwayatCalled = true,
          onFinish: () => finishCalled = true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 20));
      expect(client.requests, isEmpty);

      expect(find.text('Pesanan Dibuat'), findsOneWidget);
      expect(find.text('MF-KASIR-1'), findsOneWidget);
      expect(find.text('Bayar di Kasir'), findsOneWidget);
      expect(find.text('Rp 33.000'), findsOneWidget);
      expect(find.text('Menunggu Pembayaran'), findsWidgets);
      expect(
        find.textContaining('Silakan lakukan pembayaran langsung di kasir'),
        findsOneWidget,
      );
      expect(find.text('Selesaikan pembayaran sebelum'), findsNothing);
      expect(find.byType(QrImageView), findsNothing);

      await _tapVisible(tester, find.byKey(const Key('lihat-riwayat-button')));
      await tester.pump();
      expect(riwayatCalled, isTrue);

      await _tapVisible(
        tester,
        find.byKey(const Key('selesai-pembayaran-button')),
      );
      await tester.pump();
      expect(finishCalled, isTrue);
    },
  );

  testWidgets(
    'MainScreen checkout with QRIS navigates to PembayaranMeeFoodScreen and returns cleanly',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now().toUtc();
      final expiresAt = now.add(const Duration(minutes: 10));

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
            jsonEncode({
              'data': [
                {
                  'id': '1',
                  'bookingCode': 'BK-1',
                  'roomName': 'Individual Desk A',
                  'nomorUnit': 'A3',
                  'ticketStatus': 'check_in',
                  'paymentStatus': 'berhasil',
                  'startAt':
                      now.subtract(const Duration(minutes: 30)).toIso8601String(),
                  'endAt': now.add(const Duration(hours: 2)).toIso8601String(),
                  'qrToken': 'qr-1',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/transaksi/saya') ||
            request.url.path.endsWith('/ruangan')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (request.url.path.endsWith('/menu')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': '101',
                  'name': 'Nasi Goreng',
                  'category': 'makanan',
                  'price': 25000,
                  'status': 'tersedia',
                  'photo_url': '',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/meefood/orders') &&
            request.method == 'GET') {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (request.url.path.endsWith('/meefood/orders') &&
            request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'MF-QR-E2E',
                'pesananId': '30',
                'bookingId': '1',
                'transaksiId': '31',
                'transactionCode': 'TR-31',
                'midtransOrderId': 'TR-31',
                'namaPemesan': 'Wandy',
                'meja': 'A3',
                'items': [
                  {
                    'menuId': '101',
                    'nama': 'Nasi Goreng',
                    'harga': 25000,
                    'jumlah': 1,
                  },
                ],
                'total': 25000,
                'metodePembayaran': 'QRIS',
                'status': 'Menunggu Pembayaran',
                'paymentStatus': 'menunggu_pembayaran',
                'qrUrl': '',
                'qrString': '00020101021226620014COM.GO-JEK.WWW',
                'expiresAt': expiresAt.toIso8601String(),
              },
            }),
            201,
          );
        }
        if (request.url.path.endsWith('/pembayaran/TR-31/status')) {
          return http.Response(
            jsonEncode({
              'data': {
                'midtransOrderId': 'TR-31',
                'paymentStatus': 'menunggu_pembayaran',
                'grossAmount': 25000,
                'expiresAt': expiresAt.toIso8601String(),
                'bookingId': null,
                'ticketActive': false,
              },
            }),
            200,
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

      await _tapVisible(tester, find.byKey(const Key('add-menu-101')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('view-cart-button')));
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const Key('meefood-method-QRIS')));
      await tester.pump();
      await _tapVisible(
        tester,
        find.byKey(const Key('submit-meefood-order-button')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(KeranjangMeeFoodScreen), findsNothing);
      expect(find.byType(PembayaranMeeFoodScreen), findsOneWidget);
      expect(find.text('MF-QR-E2E'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('lihat-riwayat-button')));
      await tester.pumpAndSettle();
      expect(find.byType(RiwayatMeeFoodScreen), findsOneWidget);
      expect(find.text('Kamu belum punya pesanan'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
