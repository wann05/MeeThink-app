import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mobile/models/meefood.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/meefood_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/meefood/detail_pesanan_meefood_screen.dart';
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

Map<String, dynamic> _orderRow({
  required String id,
  String namaPemesan = 'Wandy',
  String meja = 'A3',
  String metode = 'QRIS',
  required String paymentStatus,
  String? rawStatus,
  DateTime? expiresAt,
  DateTime? createdAt,
  int total = 33000,
  List<Map<String, dynamic>>? items,
}) {
  return {
    'id': id,
    'pesananId': 'p-$id',
    'transaksiId': 't-$id',
    'bookingId': '1',
    'transactionCode': 'TR-$id',
    'midtransOrderId': metode == 'QRIS' ? 'TR-$id' : null,
    'createdAt': (createdAt ?? DateTime.utc(2026, 12, 30, 5, 0))
        .toIso8601String(),
    'namaPemesan': namaPemesan,
    'meja': meja,
    'items': items ??
        const [
          {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 25000},
          {'nama': 'Es Teh', 'jumlah': 1, 'harga': 8000},
        ],
    'total': total,
    'metodePembayaran': metode,
    'paymentStatus': paymentStatus,
    if (rawStatus != null) 'status': rawStatus,
    'qrUrl': '',
    'qrString': metode == 'QRIS' ? '00020101021226620014COM.GO-JEK.WWW' : '',
    'expiresAt': expiresAt?.toIso8601String(),
  };
}

Widget _buildRiwayat({
  required ApiService api,
  required MeeFoodProvider provider,
  DateTime Function()? nowProvider,
  bool loadOnInit = false,
  ValueChanged<MeeFoodOrder>? onOpenDetail,
  ValueChanged<MeeFoodOrder>? onOpenPembayaran,
}) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: RiwayatMeeFoodScreen(
        nowProvider: nowProvider,
        loadOnInit: loadOnInit,
        onOpenDetail: onOpenDetail ?? (_) {},
        onOpenPembayaran: onOpenPembayaran ?? (_) {},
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
  test('MeeFoodOrder derives status from paymentStatus instead of stale status', () {
    final now = DateTime.utc(2026, 12, 30, 5, 0);

    final mismatchedPending = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-M1',
        paymentStatus: 'menunggu_pembayaran',
        rawStatus: 'Selesai',
        expiresAt: now.add(const Duration(minutes: 5)),
      ),
    );
    expect(mismatchedPending.status, 'Menunggu Pembayaran');
    expect(mismatchedPending.effectiveStatusAt(now), 'Menunggu Pembayaran');
    expect(mismatchedPending.canPayQrisAt(now), isTrue);

    final mismatchedPaid = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-M2',
        paymentStatus: 'berhasil',
        rawStatus: 'Menunggu Pembayaran',
      ),
    );
    expect(mismatchedPaid.status, 'Selesai');
    expect(mismatchedPaid.isPaid, isTrue);
    expect(mismatchedPaid.canPayQrisAt(now), isFalse);

    final mismatchedUnknown = MeeFoodOrder.fromApi(
      _orderRow(
        id: 'MF-M3',
        paymentStatus: 'deny',
        rawStatus: 'Menunggu Pembayaran',
      ),
    );
    expect(mismatchedUnknown.status, 'Gagal');
    expect(mismatchedUnknown.canPayQrisAt(now), isFalse);
  });

  testWidgets('RiwayatMeeFoodScreen renders empty and error states and reloads', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var shouldFail = true;
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/meefood/orders')) {
        if (shouldFail) {
          return http.Response(jsonEncode({'message': 'Server sibuk'}), 500);
        }
        return http.Response(jsonEncode({'data': const []}), 200);
      }
      if (request.url.path.endsWith('/reservasi') ||
          request.url.path.endsWith('/menu')) {
        return http.Response(jsonEncode({'data': const []}), 200);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final api = _makeApi(client);
    final provider = MeeFoodProvider(api: api);
    await provider.load();

    await tester.pumpWidget(_buildRiwayat(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat pesanan'), findsOneWidget);
    expect(find.text('Server sibuk'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Kamu belum punya pesanan'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets(
    'RiwayatMeeFoodScreen renders orders at 360px, filters/resets, and routes Pay/Detail',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.utc(2026, 12, 30, 5, 0);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/reservasi') ||
            request.url.path.endsWith('/menu')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (request.url.path.endsWith('/meefood/orders')) {
          return http.Response(
            jsonEncode({
              'data': [
                _orderRow(
                  id: 'MF-QR-LIVE',
                  namaPemesan: 'Wandy',
                  meja: 'A3',
                  metode: 'QRIS',
                  paymentStatus: 'menunggu_pembayaran',
                  rawStatus: 'Selesai', // intentionally stale on API
                  expiresAt: now.add(const Duration(minutes: 8)),
                  total: 51000,
                  items: const [
                    {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 25000},
                    {'nama': 'Es Teh', 'jumlah': 1, 'harga': 8000},
                    {'nama': 'Kopi Susu', 'jumlah': 1, 'harga': 18000},
                  ],
                ),
                _orderRow(
                  id: 'MF-QR-EXP',
                  namaPemesan: 'Siti',
                  meja: 'B2',
                  metode: 'QRIS',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: now.subtract(const Duration(minutes: 1)),
                  total: 25000,
                ),
                _orderRow(
                  id: 'MF-DONE-1',
                  namaPemesan: 'Budi',
                  meja: 'C1',
                  metode: 'Bayar di Kasir',
                  paymentStatus: 'berhasil',
                  rawStatus: 'Menunggu Pembayaran', // stale on API
                  total: 33000,
                ),
              ],
            }),
            200,
          );
        }
        throw StateError('Unexpected request: ${request.method} ${request.url}');
      });

      final api = _makeApi(client);
      final provider = MeeFoodProvider(api: api, nowProvider: () => now);
      await provider.load();

      MeeFoodOrder? openedDetail;
      MeeFoodOrder? openedPayment;

      await tester.pumpWidget(
        _buildRiwayat(
          api: api,
          provider: provider,
          nowProvider: () => now,
          onOpenDetail: (order) => openedDetail = order,
          onOpenPembayaran: (order) => openedPayment = order,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Riwayat MeeFood'), findsOneWidget);
      expect(find.text('MF-QR-LIVE'), findsOneWidget);
      expect(find.text('+1 menu lainnya'), findsOneWidget);
      expect(find.text('MF-QR-EXP'), findsOneWidget);
      expect(find.text('MF-DONE-1'), findsOneWidget);

      // Only unpaid & non-expired QRIS gets Bayar button
      expect(find.byKey(const Key('pay-order-MF-QR-LIVE')), findsOneWidget);
      expect(find.byKey(const Key('pay-order-MF-QR-EXP')), findsNothing);
      expect(find.byKey(const Key('pay-order-MF-DONE-1')), findsNothing);

      await _tapVisible(
        tester,
        find.byKey(const Key('pay-order-MF-QR-LIVE')),
      );
      await tester.pump();
      expect(openedPayment?.id, 'MF-QR-LIVE');

      await _tapVisible(
        tester,
        find.byKey(const Key('detail-order-MF-DONE-1')),
      );
      await tester.pump();
      expect(openedDetail?.id, 'MF-DONE-1');
      expect(openedDetail?.status, 'Selesai');

      // Filter by status Kadaluwarsa -> only expired QRIS shown
      await _tapVisible(
        tester,
        find.byKey(const Key('riwayat-status-Kadaluwarsa')),
      );
      await tester.pumpAndSettle();
      expect(find.text('MF-QR-EXP'), findsOneWidget);
      expect(find.text('MF-QR-LIVE'), findsNothing);
      expect(find.text('MF-DONE-1'), findsNothing);

      // Reset filter via chip
      await _tapVisible(
        tester,
        find.byKey(const Key('riwayat-reset-filter-chip')),
      );
      await tester.pumpAndSettle();
      expect(find.text('MF-QR-LIVE'), findsOneWidget);

      // Search non-matching -> shows empty search state with Reset filter
      await tester.enterText(
        find.byKey(const Key('riwayat-search-field')),
        'tidak-ada',
      );
      await tester.pumpAndSettle();
      expect(find.text('Pesanan tidak ditemukan'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('riwayat-empty-reset-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('MF-QR-LIVE'), findsOneWidget);
      expect(find.text('MF-DONE-1'), findsOneWidget);
    },
  );

  testWidgets(
    'DetailPesananMeeFoodScreen shows items, kasir reminder, expired QRIS, and live status sync',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.utc(2026, 12, 30, 5, 0);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/reservasi') ||
            request.url.path.endsWith('/menu')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (request.url.path.endsWith('/meefood/orders')) {
          return http.Response(
            jsonEncode({
              'data': [
                _orderRow(
                  id: 'MF-DET-QR',
                  metode: 'QRIS',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: now.add(const Duration(minutes: 6)),
                  total: 33000,
                ),
                _orderRow(
                  id: 'MF-DET-KASIR',
                  metode: 'Bayar di Kasir',
                  paymentStatus: 'menunggu_pembayaran',
                  total: 25000,
                  items: const [
                    {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 25000},
                  ],
                ),
                _orderRow(
                  id: 'MF-DET-EXP',
                  metode: 'QRIS',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: now.subtract(const Duration(seconds: 5)),
                  total: 25000,
                ),
              ],
            }),
            200,
          );
        }
        throw StateError('Unexpected request: ${request.method} ${request.url}');
      });

      final api = _makeApi(client);
      final provider = MeeFoodProvider(api: api, nowProvider: () => now);
      await provider.load();

      MeeFoodOrder? continuedOrder;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiService>.value(value: api),
            ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: DetailPesananMeeFoodScreen(
              order: provider.orders[0],
              onContinuePayment: (o) => continuedOrder = o,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MF-DET-QR'), findsOneWidget);
      expect(find.text('TR-MF-DET-QR'), findsOneWidget);
      expect(find.text('Rincian MeeFood'), findsOneWidget);
      expect(find.text('Nasi Goreng'), findsOneWidget);
      expect(find.text('1 x Rp 25.000'), findsOneWidget);
      expect(find.byKey(const Key('continue-payment-button')), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('continue-payment-button')),
      );
      await tester.pump();
      expect(continuedOrder?.id, 'MF-DET-QR');

      // Live update via provider changes detail badge to Selesai & hides continue button
      provider.updateOrderFromStatus('TR-MF-DET-QR', paymentStatus: 'berhasil');
      await tester.pumpAndSettle();
      expect(find.text('Selesai'), findsWidgets);
      expect(find.byKey(const Key('continue-payment-button')), findsNothing);

      // Kasir pending order shows kasir reminder instead of Lanjutkan Pembayaran
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiService>.value(value: api),
            ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: DetailPesananMeeFoodScreen(
              order: provider.orders[1],
              onContinuePayment: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('continue-payment-button')), findsNothing);
      expect(
        find.textContaining('Silakan lakukan pembayaran langsung di kasir'),
        findsOneWidget,
      );

      // Expired QRIS derived as Kadaluwarsa & hides Lanjutkan Pembayaran
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiService>.value(value: api),
            ChangeNotifierProvider<MeeFoodProvider>.value(value: provider),
          ],
          child: MaterialApp(
            theme: AppTheme.theme,
            home: DetailPesananMeeFoodScreen(
              order: provider.orders[2],
              onContinuePayment: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kadaluwarsa'), findsWidgets);
      expect(find.byKey(const Key('continue-payment-button')), findsNothing);
    },
  );

  testWidgets(
    'MainScreen navigates History -> Detail -> Pembayaran QR without creating new order',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now().toUtc();
      final expiresAt = now.add(const Duration(minutes: 9));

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
            request.url.path.endsWith('/menu')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (request.url.path.endsWith('/meefood/orders') &&
            request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'data': [
                _orderRow(
                  id: 'MF-REOPEN-QR',
                  metode: 'QRIS',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: expiresAt,
                  total: 33000,
                ),
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/pembayaran/TR-MF-REOPEN-QR/status')) {
          return http.Response(
            jsonEncode({
              'data': {
                'midtransOrderId': 'TR-MF-REOPEN-QR',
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

      // Open MeeFood even with 0 active tickets -> tap top-right History icon
      await tester.tap(find.text('MeeFood').last);
      await tester.pumpAndSettle();
      expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('meefood-history-button')));
      await tester.pumpAndSettle();

      expect(find.byType(RiwayatMeeFoodScreen), findsOneWidget);
      expect(find.text('MF-REOPEN-QR'), findsOneWidget);

      // Open Detail -> tap Lanjutkan Pembayaran -> opens PembayaranMeeFoodScreen with QR
      await _tapVisible(
        tester,
        find.byKey(const Key('detail-order-MF-REOPEN-QR')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DetailPesananMeeFoodScreen), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('continue-payment-button')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PembayaranMeeFoodScreen), findsOneWidget);
      expect(find.text('MF-REOPEN-QR'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(client.countPath('/meefood/orders', method: 'POST'), 0);

      // Lihat Riwayat Pesanan returns cleanly back to existing RiwayatMeeFoodScreen
      await _tapVisible(tester, find.byKey(const Key('lihat-riwayat-button')));
      await tester.pumpAndSettle();
      expect(find.byType(RiwayatMeeFoodScreen), findsOneWidget);
      expect(find.byType(DetailPesananMeeFoodScreen), findsNothing);
      expect(client.countPath('/meefood/orders', method: 'POST'), 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
