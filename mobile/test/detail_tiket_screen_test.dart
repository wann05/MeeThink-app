import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mobile/models/booking.dart';
import 'package:mobile/providers/tiket_provider.dart';
import 'package:mobile/screens/beranda/widgets/qr_sheet.dart';
import 'package:mobile/screens/tiket/detail_tiket_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  int detailCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.contains('/reservasi/')) {
      detailCount++;
    }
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

Map<String, dynamic> _detailRow({
  required String id,
  required String bookingCode,
  required String ticketStatus,
  required String paymentStatus,
  String qrToken = '',
  String? midtransOrderId,
  String? transactionCode,
  DateTime? expiresAt,
  num grossAmount = 120000,
}) {
  final startAt = DateTime.utc(2026, 12, 30, 2, 0); // 09.00 WIB
  final endAt = DateTime.utc(2026, 12, 30, 4, 0); // 11.00 WIB
  return {
    'id': id,
    'bookingCode': bookingCode,
    'ruanganId': '7',
    'nomorUnit': 'A3',
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'ticketStatus': ticketStatus,
    'status': ticketStatus,
    'issuedAt': DateTime.utc(2026, 12, 29, 1, 0).toIso8601String(),
    'createdAt': DateTime.utc(2026, 12, 29, 1, 0).toIso8601String(),
    'qrToken': qrToken,
    'paymentStatus': paymentStatus,
    'paymentChannel': 'bca',
    'paymentType': 'bank_transfer',
    'transactionCode': transactionCode,
    'grossAmount': grossAmount,
    'expiresAt': expiresAt?.toIso8601String(),
    'midtransOrderId': midtransOrderId,
    'room': {
      'id': '7',
      'name': 'Ruang Individual A',
      'jenis_name': 'Individual Desk',
      'price_per_hour': 60000,
      'capacity_max': 1,
      'status': 'tersedia',
    },
  };
}

Widget _buildScreen({
  required ApiService api,
  required TiketProvider provider,
  required String bookingId,
  FutureOr<void> Function(Booking)? onPayTicket,
  DateTime Function()? nowProvider,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<TiketProvider>.value(value: provider),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: DetailTiketScreen(
        bookingId: bookingId,
        onPayTicket: onPayTicket ?? (_) {},
        nowProvider: nowProvider,
      ),
    ),
  );
}

void main() {
  testWidgets('loads detail, shows QR zoom sheet, info cards at 360px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.utc(2026, 12, 30, 2, 30); // before endAt
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi/10')) {
        return http.Response(
          jsonEncode({
            'data': _detailRow(
              id: '10',
              bookingCode: 'BK-10',
              ticketStatus: 'belum_check_in',
              paymentStatus: 'berhasil',
              qrToken: 'qr-token-10',
              midtransOrderId: 'MT-10',
            ),
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);
    final provider = TiketProvider(api: api, nowProvider: () => now);

    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        bookingId: '10',
        nowProvider: () => now,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Detail Tiket'), findsOneWidget);
    expect(find.byKey(const Key('detail-qr-image')), findsOneWidget);
    expect(find.text('Informasi Tiket'), findsOneWidget);
    expect(find.text('Informasi Ruangan'), findsOneWidget);
    expect(find.text('Pembayaran'), findsOneWidget);
    expect(find.text('MT-10'), findsOneWidget);
    expect(find.text('BK-10'), findsOneWidget);
    expect(find.text('Ruang Individual A'), findsNothing); // not shown as title in detail
    expect(find.text('Individual Desk'), findsOneWidget);
    expect(find.text('A3'), findsOneWidget);
    expect(find.text('Rp 60.000'), findsOneWidget);
    expect(find.text('Rp 120.000'), findsOneWidget);
    expect(find.text('1 Orang'), findsOneWidget);
    expect(find.text('BCA Virtual Account'), findsOneWidget);

    await tester.tap(find.byKey(const Key('detail-qr-zoom')));
    await tester.pumpAndSettle();
    expect(find.byType(QrSheet), findsOneWidget);
    expect(find.byType(QrImageView), findsNWidgets(2)); // detail + sheet

    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(QrSheet), findsNothing);
  });

  testWidgets('shows pending state with pay button, WIB deadline, anti-double tap', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime.utc(2026, 12, 30, 2, 0);
    final expiresAt = DateTime.utc(2026, 12, 30, 5, 15); // 12.15 WIB
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi/11')) {
        return http.Response(
          jsonEncode({
            'data': _detailRow(
              id: '11',
              bookingCode: 'BK-11',
              ticketStatus: 'pending',
              paymentStatus: 'menunggu_pembayaran',
              qrToken: '',
              transactionCode: 'TRX-11',
              expiresAt: expiresAt,
            ),
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);
    final provider = TiketProvider(api: api, nowProvider: () => now);

    var payCalls = 0;
    final completer = Completer<void>();
    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        bookingId: '11',
        nowProvider: () => now,
        onPayTicket: (_) {
          payCalls++;
          return completer.future;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('detail-qr-failed-image')), findsOneWidget);
    expect(find.text('Bayar Sekarang'), findsOneWidget);
    expect(
      find.text(
        'Pilih metode pembayaran apa pun. Batas waktu pembayaran tetap Bayar sebelum 30 Desember 2026 12.15 WIB.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('30 Desember 2026 12.15 WIB'),
      findsWidgets,
    );

    await tester.tap(find.byKey(const Key('detail-pay-button')));
    await tester.pump();
    expect(find.text('Memuat...'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('detail-pay-button')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(payCalls, 1);

    completer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('shows error then retries, and shows failed QR for selesai', (
    WidgetTester tester,
  ) async {
    final now = DateTime.utc(2026, 12, 30, 8, 0); // after endAt
    var fail = true;
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi/12')) {
        if (fail) {
          return http.Response(jsonEncode({'message': 'Gagal detail'}), 500);
        }
        return http.Response(
          jsonEncode({
            'data': _detailRow(
              id: '12',
              bookingCode: 'BK-12',
              ticketStatus: 'selesai',
              paymentStatus: 'berhasil',
              qrToken: 'qr-12',
            ),
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);
    final provider = TiketProvider(api: api, nowProvider: () => now);

    await tester.pumpWidget(
      _buildScreen(
        api: api,
        provider: provider,
        bookingId: '12',
        nowProvider: () => now,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Gagal detail'), findsOneWidget);
    fail = false;
    await tester.tap(find.byKey(const Key('detail-retry-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('detail-qr-failed-image')), findsOneWidget);
    expect(
      find.text(
        'Tiket ini sudah selesai digunakan, sehingga QR tidak dapat dipakai lagi untuk check-in.',
      ),
      findsOneWidget,
    );
    expect(find.text('Selesai'), findsOneWidget);
  });
}
