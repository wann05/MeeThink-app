import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/providers/riwayat_transaksi_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/meefood/detail_pesanan_meefood_screen.dart';
import 'package:mobile/screens/profil/profil_screen.dart';
import 'package:mobile/screens/riwayat/riwayat_transaksi_screen.dart';
import 'package:mobile/screens/tiket/detail_tiket_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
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
      'phone': '08123456789',
      'role': 'user',
    }),
  });
  return ApiService(storage: const FlutterSecureStorage(), client: client);
}

List<Map<String, dynamic>> _sampleTransaksi() => [
      {
        'id': 'TR-BOOK-1',
        'tanggal': '2026-12-30T05:00:00.000Z',
        'jenis': 'Booking Ruangan',
        'metode': 'BCA Virtual Account',
        'status': 'Berhasil',
        'total': 70000,
        'kodeSumber': 'BK-101',
        'booking': {
          'kode': 'BK-101',
          'ruangan': 'Individual Desk A',
          'tanggalPenggunaan': '30 Desember 2026',
          'mulai': '12.00',
          'selesai': '14.00',
          'durasi': '2 Jam',
        },
      },
      {
        'id': 'TR-FOOD-1',
        'tanggal': '2026-12-30T06:00:00.000Z',
        'jenis': 'Mee Food',
        'metode': 'QRIS',
        'status': 'Menunggu Pembayaran',
        'total': 33000,
        'kodeSumber': 'MF-202',
        'pesanan': {
          'kode': 'MF-202',
          'meja': 'A3',
          'items': [
            {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 25000},
            {'nama': 'Es Teh', 'jumlah': 1, 'harga': 8000},
          ],
        },
      },
    ];

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  testWidgets(
    'RiwayatTransaksiScreen renders summary, cards, and filters Semua/Tiket/MeeFood at 360px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/transaksi/saya')) {
          return http.Response(jsonEncode({'data': _sampleTransaksi()}), 200);
        }
        throw StateError('Unexpected ${request.url}');
      });

      final provider = RiwayatTransaksiProvider(api: _makeApi(client));
      await provider.load();

      await tester.pumpWidget(
        ChangeNotifierProvider<RiwayatTransaksiProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.theme,
            home: RiwayatTransaksiScreen(onOpenPesanan: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Riwayat Transaksi'), findsOneWidget);
      expect(find.byType(DataTable), findsNothing);
      expect(find.text('TR-BOOK-1'), findsOneWidget);
      expect(find.text('TR-FOOD-1'), findsOneWidget);

      // Filter Tiket
      await _tapVisible(tester, find.byKey(const Key('transaksi-filter-Tiket')));
      await tester.pumpAndSettle();
      expect(find.text('TR-BOOK-1'), findsOneWidget);
      expect(find.text('TR-FOOD-1'), findsNothing);

      // Filter MeeFood
      await _tapVisible(
        tester,
        find.byKey(const Key('transaksi-filter-MeeFood')),
      );
      await tester.pumpAndSettle();
      expect(find.text('TR-FOOD-1'), findsOneWidget);
      expect(find.text('TR-BOOK-1'), findsNothing);

      // Reset filter via chip
      await _tapVisible(tester, find.byKey(const Key('transaksi-reset-chip')));
      await tester.pumpAndSettle();
      expect(find.text('TR-BOOK-1'), findsOneWidget);
      expect(find.text('TR-FOOD-1'), findsOneWidget);

      // Search non-matching -> empty reset
      await tester.enterText(
        find.byKey(const Key('transaksi-search-field')),
        'zzzzzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('transaksi-empty-reset-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('TR-BOOK-1'), findsOneWidget);
    },
  );

  testWidgets(
    'MainScreen opens RiwayatTransaksi from Beranda Lihat semua and aksi cepat Riwayat, resolves DetailTiket & DetailPesananMeeFood, and excludes it from Profil',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now().toUtc();
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': '1',
                'name': 'Wandy',
                'email': 'wandy@example.com',
                'phone': '08123456789',
                'role': 'user',
              },
              'accessToken': 'access-baru',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': '1',
                'name': 'Wandy',
                'email': 'wandy@example.com',
                'phone': '08123456789',
                'role': 'user',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/transaksi/saya')) {
          return http.Response(jsonEncode({'data': _sampleTransaksi()}), 200);
        }
        if (request.url.path.endsWith('/ruangan')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (request.url.path.endsWith('/reservasi/101')) {
          return http.Response(
            jsonEncode({
              'data': {
                'id': '101',
                'bookingCode': 'BK-101',
                'ruanganId': '5',
                'nomorUnit': 'A3',
                'ticketStatus': 'belum_check_in',
                'paymentStatus': 'berhasil',
                'paymentChannel': 'bca',
                'paymentType': 'bank_transfer',
                'grossAmount': 70000,
                'qrToken': 'qr-101',
                'startAt': now.add(const Duration(hours: 2)).toIso8601String(),
                'endAt': now.add(const Duration(hours: 4)).toIso8601String(),
                'room': {
                  'id': '5',
                  'name': 'Individual Desk A',
                  'jenis_name': 'Individual Desk',
                  'price_per_hour': 35000,
                  'capacity_max': 1,
                  'status': 'tersedia',
                  'photos': const [],
                  'fasilitas': const [],
                  'aturan_penggunaan': const [],
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/reservasi')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': '101',
                  'bookingCode': 'BK-101',
                  'roomName': 'Individual Desk A',
                  'nomorUnit': 'A3',
                  'ticketStatus': 'belum_check_in',
                  'paymentStatus': 'berhasil',
                  'grossAmount': 70000,
                  'qrToken': 'qr-101',
                  'startAt': now.add(const Duration(hours: 2)).toIso8601String(),
                  'endAt': now.add(const Duration(hours: 4)).toIso8601String(),
                },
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
                  'id': 'MF-202',
                  'pesananId': '202',
                  'transaksiId': 't-202',
                  'transactionCode': 'TR-FOOD-1',
                  'namaPemesan': 'Wandy',
                  'meja': 'A3',
                  'items': [
                    {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 25000},
                    {'nama': 'Es Teh', 'jumlah': 1, 'harga': 8000},
                  ],
                  'total': 33000,
                  'metodePembayaran': 'QRIS',
                  'paymentStatus': 'menunggu_pembayaran',
                  'expiresAt':
                      now.add(const Duration(minutes: 9)).toIso8601String(),
                },
              ],
            }),
            200,
          );
        }
        throw StateError('Unexpected ${request.method} ${request.url}');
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

      // 1) Open via Beranda "Lihat semua" -> tap Lihat Pesanan on Tiket
      await _tapVisible(tester, find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.byType(RiwayatTransaksiScreen), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('lihat-pesanan-TR-BOOK-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DetailTiketScreen), findsOneWidget);
      expect(find.text('BK-101'), findsOneWidget);

      // Return to Beranda
      Navigator.of(tester.element(find.byType(DetailTiketScreen)))
          .popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();

      // 2) Open via Beranda aksi cepat "Riwayat" -> tap Lihat Pesanan on MeeFood
      await _tapVisible(tester, find.text('Riwayat').first);
      await tester.pumpAndSettle();
      expect(find.byType(RiwayatTransaksiScreen), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('lihat-pesanan-TR-FOOD-1')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DetailPesananMeeFoodScreen), findsOneWidget);
      expect(find.text('MF-202'), findsOneWidget);

      // Return to Beranda -> open Profil -> confirm NO "Riwayat Transaksi" menu
      Navigator.of(tester.element(find.byType(DetailPesananMeeFoodScreen)))
          .popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profil').last);
      await tester.pumpAndSettle();
      expect(find.byType(ProfilScreen), findsOneWidget);
      expect(find.text('Riwayat Transaksi'), findsNothing);
    },
  );
}
