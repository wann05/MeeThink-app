import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mobile/models/booking.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/tiket_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/ruangan/ruangan_screen.dart';
import 'package:mobile/screens/tiket/tiket_screen.dart';
import 'package:mobile/screens/tiket/widgets/tiket_gagal_view.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';
import 'package:mobile/widgets/status_badge.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  int reservasiCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.path.endsWith('/reservasi')) {
      reservasiCount++;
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

Map<String, dynamic> _bookingRow({
  required String id,
  required String bookingCode,
  required String roomName,
  String nomorUnit = 'A3',
  required String ticketStatus,
  required String paymentStatus,
  String qrToken = '',
  num? grossAmount = 75000,
  required DateTime startAt,
  required DateTime endAt,
  DateTime? expiresAt,
}) {
  return {
    'id': id,
    'bookingCode': bookingCode,
    'ruanganId': '5',
    'roomName': roomName,
    'jenisName': 'Individual Desk',
    'nomorUnit': nomorUnit,
    'ticketStatus': ticketStatus,
    'status': ticketStatus,
    'paymentStatus': paymentStatus,
    'paymentChannel': 'bca',
    'paymentType': 'bank_transfer',
    'grossAmount': grossAmount,
    'amount': grossAmount,
    'qrToken': qrToken,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'createdAt': startAt.toIso8601String(),
  };
}

Widget _buildScreen({
  required ApiService api,
  required TiketProvider provider,
  VoidCallback? onSwitchToRuangan,
  ValueChanged<Booking>? onOpenDetail,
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
      home: Scaffold(
        backgroundColor: AppColors.thinPurple,
        body: SafeArea(
          child: TiketScreen(
            onSwitchToRuangan: onSwitchToRuangan ?? () {},
            onOpenDetail: onOpenDetail ?? (_) {},
            onPayTicket: onPayTicket ?? (_) {},
            nowProvider: nowProvider,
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
  testWidgets(
    'shows TiketGagalView when 0 tickets and handles error retry at 360px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var failFirst = true;
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/reservasi')) {
          if (failFirst) {
            return http.Response(jsonEncode({'message': 'Gagal memuat'}), 500);
          }
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        throw StateError('Unexpected request: ${request.url}');
      });

      final api = _makeApi(client);
      final provider = TiketProvider(api: api);
      await provider.load();

      var switched = false;
      await tester.pumpWidget(
        _buildScreen(
          api: api,
          provider: provider,
          onSwitchToRuangan: () => switched = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat'), findsOneWidget);
      failFirst = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(TiketGagalView), findsOneWidget);
      expect(find.text('Tidak ada tiket aktif'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);

      await _tapVisible(tester, find.byKey(const Key('tiket-reservasi-button')));
      await tester.pump();
      expect(switched, isTrue);
    },
  );

  testWidgets(
    'renders Aktif and Riwayat (Opsi B only) at 360px, prevents double tap on Bayar Sekarang, and filters history',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.utc(2026, 12, 30, 5, 0); // 12.00 WIB
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/reservasi')) {
          return http.Response(
            jsonEncode({
              'data': [
                _bookingRow(
                  id: '10',
                  bookingCode: 'BK-PENDING',
                  roomName: 'Ruang Pending',
                  nomorUnit: 'P1',
                  ticketStatus: 'pending',
                  paymentStatus: 'menunggu_pembayaran',
                  expiresAt: DateTime.utc(2026, 12, 30, 5, 15), // 12.15 WIB
                  grossAmount: 60000,
                  startAt: now.add(const Duration(days: 2)),
                  endAt: now.add(const Duration(days: 2, hours: 2)),
                ),
                _bookingRow(
                  id: '11',
                  bookingCode: 'BK-AKTIF',
                  roomName: 'Ruang Checkin',
                  nomorUnit: 'A1',
                  ticketStatus: 'check_in',
                  paymentStatus: 'berhasil',
                  qrToken: 'qr-11',
                  grossAmount: 90000,
                  startAt: now.subtract(const Duration(minutes: 15)),
                  endAt: now.add(const Duration(hours: 1)),
                ),
                _bookingRow(
                  id: '12',
                  bookingCode: 'BK-SELESAI',
                  roomName: 'Ruang Selesai',
                  nomorUnit: 'S1',
                  ticketStatus: 'selesai',
                  paymentStatus: 'berhasil',
                  grossAmount: 50000,
                  startAt: now.subtract(const Duration(days: 1)),
                  endAt: now.subtract(const Duration(days: 1)).add(const Duration(hours: 1)),
                ),
                _bookingRow(
                  id: '13',
                  bookingCode: 'BK-BATAL',
                  roomName: 'Ruang Dibatalkan',
                  nomorUnit: 'D1',
                  ticketStatus: 'pending',
                  paymentStatus: 'dibatalkan',
                  grossAmount: null,
                  startAt: now.subtract(const Duration(days: 2)),
                  endAt: now.subtract(const Duration(days: 2)).add(const Duration(hours: 1)),
                ),
              ],
            }),
            200,
          );
        }
        throw StateError('Unexpected request: ${request.url}');
      });

      final api = _makeApi(client);
      final provider = TiketProvider(api: api, nowProvider: () => now);
      await provider.load();

      Booking? detailed;
      var payCalls = 0;
      final payCompleter = Completer<void>();

      await tester.pumpWidget(
        _buildScreen(
          api: api,
          provider: provider,
          nowProvider: () => now,
          onOpenDetail: (b) => detailed = b,
          onPayTicket: (b) {
            payCalls++;
            return payCompleter.future;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Tab Aktif shows only active tickets, not Selesai or Dibatalkan
      expect(find.text('Ruang Checkin'), findsOneWidget);
      expect(find.text('Ruang Pending'), findsOneWidget);
      expect(find.text('Ruang Selesai'), findsNothing);
      expect(find.text('Ruang Dibatalkan'), findsNothing);

      // QR renders for Check-in, WIB deadline & Bayar Sekarang render for Pending
      expect(find.byType(QrImageView), findsOneWidget);
      expect(
        find.text('Bayar sebelum 30 Desember 2026 12.15 WIB'),
        findsOneWidget,
      );

      // Tap active card opens detail
      await _tapVisible(tester, find.byKey(const Key('active-ticket-11')));
      await tester.pump();
      expect(detailed?.id, 'BK-AKTIF');

      // Anti-double tap on Bayar Sekarang
      await _tapVisible(tester, find.byKey(const Key('pay-ticket-10')));
      await tester.pump();
      expect(find.text('Memuat...'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('pay-ticket-10')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(payCalls, 1);

      payCompleter.complete();
      await tester.pumpAndSettle();

      // Switch to Tab Riwayat
      await _tapVisible(tester, find.byKey(const Key('tiket-tab-riwayat')));
      await tester.pumpAndSettle();

      // Riwayat shows ONLY Selesai, Kadaluwarsa, Gagal, Dibatalkan (no Pending/Check-in)
      expect(find.text('Ruang Selesai'), findsOneWidget);
      expect(find.text('Ruang Dibatalkan'), findsOneWidget);
      expect(find.text('Ruang Checkin'), findsNothing);
      expect(find.text('Ruang Pending'), findsNothing);

      // Chip filter ONLY has Opsi B options
      expect(find.byKey(const Key('tiket-status-Semua Status')), findsOneWidget);
      expect(find.byKey(const Key('tiket-status-Selesai')), findsOneWidget);
      expect(find.byKey(const Key('tiket-status-Kadaluwarsa')), findsOneWidget);
      expect(find.byKey(const Key('tiket-status-Gagal')), findsOneWidget);
      expect(find.byKey(const Key('tiket-status-Dibatalkan')), findsOneWidget);
      expect(find.byKey(const Key('tiket-status-Pending')), findsNothing);
      expect(find.byKey(const Key('tiket-status-Check-in')), findsNothing);

      // Filter by Dibatalkan
      await _tapVisible(
        tester,
        find.byKey(const Key('tiket-status-Dibatalkan')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ruang Dibatalkan'), findsOneWidget);
      expect(find.text('Ruang Selesai'), findsNothing);

      // Reset via chip
      await _tapVisible(
        tester,
        find.byKey(const Key('tiket-reset-filter-chip')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ruang Selesai'), findsOneWidget);

      // Non-matching search -> empty state + Reset filter
      await tester.enterText(
        find.byKey(const Key('tiket-history-search')),
        'zzzzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('Tiket tidak ditemukan'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('tiket-empty-reset-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ruang Selesai'), findsOneWidget);
    },
  );

  testWidgets(
    'shows empty active tab shortcut when only history exists, and MainScreen syncs statuses with Beranda',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now().toUtc();
      var includeActiveTickets = false;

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
                if (includeActiveTickets)
                  _bookingRow(
                    id: '101',
                    bookingCode: 'BK-BERANDA-1',
                    roomName: 'Ruang Individual X',
                    nomorUnit: 'X1',
                    ticketStatus: 'belum_check_in',
                    paymentStatus: 'berhasil',
                    qrToken: 'qr-x1',
                    startAt: now.add(const Duration(hours: 3)),
                    endAt: now.add(const Duration(hours: 5)),
                  ),
                _bookingRow(
                  id: '102',
                  bookingCode: 'BK-HIST-1',
                  roomName: 'Ruang Lama Y',
                  nomorUnit: 'Y1',
                  ticketStatus: 'selesai',
                  paymentStatus: 'berhasil',
                  startAt: now.subtract(const Duration(days: 1)),
                  endAt: now.subtract(const Duration(days: 1)).add(const Duration(hours: 1)),
                ),
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/transaksi/saya') ||
            request.url.path.endsWith('/ruangan')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        throw StateError('Unexpected request: ${request.method} ${request.url}');
      });

      final api = _makeApi(client);
      final provider = TiketProvider(api: api, nowProvider: () => now);
      await provider.load();

      var switchedToRuangan = false;
      await tester.pumpWidget(
        _buildScreen(
          api: api,
          provider: provider,
          nowProvider: () => now,
          onSwitchToRuangan: () => switchedToRuangan = true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kamu belum punya tiket aktif'), findsOneWidget);
      await _tapVisible(
        tester,
        find.byKey(const Key('tiket-aktif-lihat-riwayat-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ruang Lama Y'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('tiket-tab-aktif')));
      await tester.pumpAndSettle();
      await _tapVisible(
        tester,
        find.byKey(const Key('tiket-aktif-pesan-button')),
      );
      await tester.pump();
      expect(switchedToRuangan, isTrue);

      // Unmount standalone widget before mounting MainScreen
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      includeActiveTickets = true;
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

      // Capture status rendered on Beranda tab
      final berandaBadge = tester.widget<StatusBadge>(
        find.byType(StatusBadge).first,
      );
      expect(berandaBadge.status, 'Belum check-in');

      // Switch to Tiket tab (index 3) -> lazy-loads TiketScreen with identical status
      await tester.tap(find.text('Tiket').last);
      await tester.pumpAndSettle();

      expect(find.byType(TiketScreen), findsOneWidget);
      expect(find.text('Ruang Individual X'), findsOneWidget);
      final tiketBadge = tester.widget<StatusBadge>(
        find.byType(StatusBadge).first,
      );
      expect(tiketBadge.status, berandaBadge.status);

      // Tapping Pesan ruangan routes back to Ruangan tab
      await _tapVisible(tester, find.byKey(const Key('tiket-tab-riwayat')));
      await tester.pumpAndSettle();
      expect(find.text('Ruang Lama Y'), findsOneWidget);

      // Switch back to Beranda -> Ruangan check via MainScreen navigation
      await tester.tap(find.text('Ruangan').last);
      await tester.pumpAndSettle();
      expect(find.byType(RuanganScreen), findsOneWidget);
    },
  );
}
