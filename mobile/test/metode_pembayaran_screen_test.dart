import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mobile/models/ruangan.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/ruangan/metode_pembayaran_screen.dart';
import 'package:mobile/screens/ruangan/tinjauan_pesanan_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<({String method, Uri url, Map<String, dynamic>? body})> requests =
      [];

  int countPathEnding(String suffix, {String? method}) => requests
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

Ruangan _sampleRoom() {
  return Ruangan.fromApi({
    'id': '7',
    'name': 'Ruang Individual A',
    'caption': 'Ruang fokus',
    'description': 'Nyaman dan tenang.',
    'capacity_max': 43,
    'price_per_hour': 60000,
    'status': 'tersedia',
    'category_id': '1',
    'category_name': 'Fokus',
    'jenis_id': '1',
    'jenis_name': 'Individual Desk',
    'fasilitas': const [],
    'photos': const [],
    'aturan_penggunaan': const [],
  });
}

TinjauanPesananResult _sampleTinjauan() {
  return TinjauanPesananResult(
    bookingId: '42',
    bookingCode: 'BK-4200001',
    room: _sampleRoom(),
    date: '2026-12-30',
    startTime: '11:00',
    endTime: '13:00',
    duration: 2,
    selectedSeat: 'A3',
    subtotal: 120000,
    biayaLainnya: 0,
    total: 120000,
  );
}

List<Map<String, dynamic>> _allMethodsFromBackend() {
  return [
    {'id': 'bca', 'name': 'BCA Virtual Account', 'type': 'bank'},
    {'id': 'bri', 'name': 'BRI Virtual Account', 'type': 'bank'},
    {'id': 'bni', 'name': 'BNI Virtual Account', 'type': 'bank'},
    {'id': 'mandiri', 'name': 'Mandiri Virtual Account', 'type': 'bank'},
    {'id': 'dana', 'name': 'DANA', 'type': 'ewallet'},
    {'id': 'gopay', 'name': 'GoPay', 'type': 'ewallet'},
    {'id': 'shopeepay', 'name': 'ShopeePay', 'type': 'ewallet'},
    {'id': 'qris', 'name': 'QRIS', 'type': 'qris'},
  ];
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

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  late String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        clipboardText = args?['text']?.toString();
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Widget buildScreen({
    required ApiService api,
    AuthProvider? auth,
    PembayaranChargeInfo? initialPaymentInfo,
    String? initialMidtransOrderId,
    VoidCallback? onSuccess,
    VoidCallback? onExpired,
    DateTime Function()? nowProvider,
    bool? showDebugQrCopy,
  }) {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ],
      child: MaterialApp(
        theme: AppTheme.theme,
        home: MetodePembayaranScreen(
          pesanan: _sampleTinjauan(),
          initialPaymentInfo: initialPaymentInfo,
          initialMidtransOrderId: initialMidtransOrderId,
          onSuccess: onSuccess,
          onExpired: onExpired,
          nowProvider: nowProvider,
          showDebugQrCopy: showDebugQrCopy,
        ),
      ),
    );
  }

  testWidgets('shows VA and QRIS only, hides e-wallets at 360px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(buildScreen(api: api));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('BCA Virtual Account'), findsOneWidget);
    expect(find.text('BRI Virtual Account'), findsOneWidget);
    expect(find.text('BNI Virtual Account'), findsOneWidget);
    expect(find.text('Mandiri Virtual Account'), findsOneWidget);

    // E-wallet never shown
    expect(find.text('DANA'), findsNothing);
    expect(find.text('GoPay'), findsNothing);
    expect(find.text('ShopeePay'), findsNothing);

    // QRIS hidden behind "Lebih banyak" initially
    expect(find.text('QRIS'), findsNothing);
    await _tapVisible(tester, find.byKey(const Key('toggle-more-methods')));
    await tester.pumpAndSettle();

    expect(find.text('QRIS'), findsWidgets);
    expect(find.text('DANA'), findsNothing);
    expect(find.text('GoPay'), findsNothing);
    expect(find.text('ShopeePay'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('charges VA, copies VA number, hides Buka Pembayaran, prevents double tap', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 10, 0, 0);
    final expires = now.add(const Duration(minutes: 15));
    final chargeCompleter = Completer<http.Response>();

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        expect(request, isA<http.Request>());
        expect(
          jsonDecode((request as http.Request).body),
          {'bookingId': '42', 'channel': 'bca'},
        );
        return chargeCompleter.future;
      }
      if (request.url.path.endsWith('/status')) {
        return http.Response(
          jsonEncode({
            'data': {
              'midtransOrderId': 'TR-42001',
              'paymentStatus': 'menunggu_pembayaran',
              'grossAmount': 120000,
              'expiresAt': expires.toIso8601String(),
              'bookingId': '42',
              'ticketActive': false,
            },
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(buildScreen(api: api, nowProvider: () => now));
    await tester.pumpAndSettle();

    // Pay button disabled before selecting a method
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('pay-button'))).onPressed,
      isNull,
    );

    await _tapVisible(tester, find.text('BCA Virtual Account'));
    await tester.pump();

    // Tap Bayar twice while charge is in flight -> only 1 POST /charge
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pay-button')));
    await tester.pump();

    expect(client.countPathEnding('/pembayaran/charge', method: 'POST'), 1);
    expect(find.text('Memproses...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('pay-button'))).onPressed,
      isNull,
    );

    chargeCompleter.complete(
      http.Response(
        jsonEncode({
          'data': {
            'bookingId': '42',
            'midtransOrderId': 'TR-42001',
            'channel': 'bca',
            'paymentType': 'bank_transfer',
            'grossAmount': 120000,
            'paymentStatus': 'menunggu_pembayaran',
            'expiresAt': expires.toIso8601String(),
            'vaNumber': '123456789012',
            'redirectUrl': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/abc',
            'ticketActive': false,
          },
        }),
        201,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('123456789012'), findsOneWidget);
    expect(find.text('Kode Transaksi: TR-42001'), findsOneWidget);
    expect(find.text('Buka Pembayaran'), findsNothing);
    expect(find.byKey(const Key('copy-qr-url-button')), findsNothing);

    await _tapVisible(tester, find.byKey(const Key('copy-va-button')));
    await tester.pump();
    expect(clipboardText, '123456789012');
    expect(find.text('Nomor Virtual Account disalin'), findsOneWidget);

    // Unmount screen cleanly to stop active timers before test ends
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('QRIS renders QR and shows Salin URL QR only in debug mode', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 10, 0, 0);
    final expires = now.add(const Duration(minutes: 15));

    _FakeClient makeQrisClient() => _FakeClient((request) async {
          if (request.url.path.endsWith('/pembayaran/metode')) {
            return http.Response(
              jsonEncode({'data': _allMethodsFromBackend()}),
              200,
            );
          }
          if (request.url.path.endsWith('/pembayaran/charge')) {
            return http.Response(
              jsonEncode({
                'data': {
                  'bookingId': '42',
                  'midtransOrderId': 'TR-QR-1',
                  'channel': 'qris',
                  'paymentType': 'qris',
                  'grossAmount': 120000,
                  'paymentStatus': 'menunggu_pembayaran',
                  'expiresAt': expires.toIso8601String(),
                  'qrUrl': '',
                  'qrString': '00020101021226620014COM.GO-JEK.WWW',
                  'ticketActive': false,
                },
              }),
              201,
            );
          }
          throw StateError('Unexpected request: ${request.url}');
        });

    // Debug mode with qrUrl present -> copy URL QR button visible and copies qrUrl
    final debugClient = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        return http.Response(
          jsonEncode({
            'data': {
              'bookingId': '42',
              'midtransOrderId': 'TR-QR-DBG',
              'channel': 'qris',
              'paymentType': 'qris',
              'grossAmount': 120000,
              'paymentStatus': 'menunggu_pembayaran',
              'expiresAt': expires.toIso8601String(),
              'qrUrl': 'https://api.sandbox.midtrans.com/v2/qris/TR-QR-DBG/qr-code',
              'qrString': '00020101021226620014COM.GO-JEK.WWW',
              'ticketActive': false,
            },
          }),
          201,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    await tester.pumpWidget(
      buildScreen(
        api: _makeApi(debugClient),
        nowProvider: () => now,
        showDebugQrCopy: true,
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('toggle-more-methods')));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('QRIS').last);
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('copy-qr-url-button')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('copy-qr-url-button')));
    await tester.pump();
    expect(
      clipboardText,
      'https://api.sandbox.midtrans.com/v2/qris/TR-QR-DBG/qr-code',
    );

    // Unmount first instance cleanly before mounting release-mode instance
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Release mode (showDebugQrCopy: false) -> Salin URL QR hidden, QrImageView renders
    await tester.pumpWidget(
      buildScreen(
        api: _makeApi(makeQrisClient()),
        nowProvider: () => now,
        showDebugQrCopy: false,
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('toggle-more-methods')));
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('QRIS').last);
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.byKey(const Key('copy-qr-url-button')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('401 MIDTRANS_* does NOT refresh, retry, or logout', (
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
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        return http.Response(
          jsonEncode({
            'message': 'Kunci Midtrans tidak valid',
            'code': 'MIDTRANS_CHARGE_FAILED',
          }),
          401,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    final api = _makeApi(client);
    final auth = AuthProvider(apiService: api);
    await auth.restoreSession();
    final refreshesBefore = client.countPathEnding('/auth/refresh');

    await tester.pumpWidget(buildScreen(api: api, auth: auth));
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('BCA Virtual Account'));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(find.text('Kunci Midtrans tidak valid'), findsOneWidget);
    expect(client.countPathEnding('/auth/refresh'), refreshesBefore);
    expect(client.countPathEnding('/pembayaran/charge'), 1);
    expect(auth.status, AuthStatus.authenticated);
  });

  testWidgets('timer uses server expiresAt and cancels order once on expiry', (
    WidgetTester tester,
  ) async {
    var fakeNow = DateTime.utc(2026, 12, 30, 10, 0, 0);
    final expiresAt = fakeNow.add(const Duration(seconds: 3));
    var expiredCalled = false;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        return http.Response(
          jsonEncode({
            'data': {
              'bookingId': '42',
              'midtransOrderId': 'TR-EXP-1',
              'channel': 'bca',
              'paymentType': 'bank_transfer',
              'grossAmount': 120000,
              'paymentStatus': 'menunggu_pembayaran',
              'expiresAt': expiresAt.toIso8601String(),
              'vaNumber': '99887766',
              'ticketActive': false,
            },
          }),
          201,
        );
      }
      if (request.url.path.endsWith('/pembayaran/TR-EXP-1/cancel')) {
        return http.Response(
          jsonEncode({
            'data': {
              'cancelled': true,
              'deleted': true,
              'midtransOrderId': 'TR-EXP-1',
              'paymentStatus': 'dibatalkan',
              'bookingId': '42',
              'ticketActive': false,
            },
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    await tester.pumpWidget(
      buildScreen(
        api: _makeApi(client),
        nowProvider: () => fakeNow,
        onExpired: () => expiredCalled = true,
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('BCA Virtual Account'));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(find.text('Selesaikan pembayaran sebelum'), findsOneWidget);
    expect(find.text('03'), findsOneWidget);

    // Advance 2 seconds -> 01 left, not expired yet
    fakeNow = fakeNow.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('01'), findsOneWidget);
    expect(client.countPathEnding('/cancel', method: 'POST'), 0);

    // Advance 1 more second -> expires, calls /cancel once and invokes onExpired
    fakeNow = fakeNow.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(client.countPathEnding('/pembayaran/TR-EXP-1/cancel', method: 'POST'), 1);
    expect(expiredCalled, isTrue);
  });

  testWidgets('polling stops on dispose and re-checks status on app resume and init', (
    WidgetTester tester,
  ) async {
    var fakeNow = DateTime.utc(2026, 12, 30, 10, 0, 0);
    final expiresAt = fakeNow.add(const Duration(minutes: 15));
    var remoteStatus = 'menunggu_pembayaran';
    var successCalled = false;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        return http.Response(
          jsonEncode({
            'data': {
              'bookingId': '42',
              'midtransOrderId': 'TR-LIFE-1',
              'channel': 'bca',
              'paymentType': 'bank_transfer',
              'grossAmount': 120000,
              'paymentStatus': 'menunggu_pembayaran',
              'expiresAt': expiresAt.toIso8601String(),
              'vaNumber': '11223344',
              'ticketActive': false,
            },
          }),
          201,
        );
      }
      if (request.url.path.endsWith('/pembayaran/TR-LIFE-1/status')) {
        return http.Response(
          jsonEncode({
            'data': {
              'midtransOrderId': 'TR-LIFE-1',
              'paymentStatus': remoteStatus,
              'grossAmount': 120000,
              'expiresAt': expiresAt.toIso8601String(),
              'bookingId': '42',
              'ticketActive': remoteStatus == 'berhasil',
            },
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      buildScreen(
        api: api,
        nowProvider: () => fakeNow,
        onSuccess: () => successCalled = true,
      ),
    );
    await tester.pumpAndSettle();

    // Charge BCA VA -> starts 5s polling
    await _tapVisible(tester, find.text('BCA Virtual Account'));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 0);

    // Advance 5s -> first automatic poll fires
    fakeNow = fakeNow.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 1);

    // App goes to background, then resumes after remote payment succeeded
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 20));
    // While paused, no background polling requests fired
    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 1);

    remoteStatus = 'berhasil';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 2);
    expect(find.text('Pembayaran Berhasil'), findsOneWidget);

    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    expect(successCalled, isTrue);

    // Unmount before re-opening with stored initialMidtransOrderId
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Re-open screen with stored initialMidtransOrderId -> checks status on init
    remoteStatus = 'menunggu_pembayaran';
    await tester.pumpWidget(
      buildScreen(
        api: api,
        nowProvider: () => fakeNow,
        initialMidtransOrderId: 'TR-LIFE-1',
      ),
    );
    await tester.pumpAndSettle();
    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 3);

    // Dispose/close screen -> polling MUST stop completely
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(client.countPathEnding('/pembayaran/TR-LIFE-1/status'), 3);
  });

  testWidgets('check status without method shows info modal', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    await tester.pumpWidget(buildScreen(api: _makeApi(client)));
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('check-status-button')));
    await tester.pumpAndSettle();

    expect(find.text('Pilih Metode Dulu'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih Metode Dulu'), findsNothing);
  });

  testWidgets('handles 410 RESERVATION_TIME_PASSED on charge by running expiry flow', (
    WidgetTester tester,
  ) async {
    var expiredCalled = false;
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/pembayaran/metode')) {
        return http.Response(
          jsonEncode({'data': _allMethodsFromBackend()}),
          200,
        );
      }
      if (request.url.path.endsWith('/pembayaran/charge')) {
        return http.Response(
          jsonEncode({
            'message': 'Waktu reservasi sudah lewat',
            'code': 'RESERVATION_TIME_PASSED',
          }),
          410,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });

    await tester.pumpWidget(
      buildScreen(
        api: _makeApi(client),
        onExpired: () => expiredCalled = true,
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('BCA Virtual Account'));
    await tester.pump();
    await _tapVisible(tester, find.byKey(const Key('pay-button')));
    await tester.pumpAndSettle();

    expect(expiredCalled, isTrue);
  });
}
