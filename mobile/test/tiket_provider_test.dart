import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:mobile/models/booking.dart';
import 'package:mobile/providers/tiket_provider.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/utils/format.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<({String method, Uri url})> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add((method: request.method, url: request.url));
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
  String jenisName = 'Individual Desk',
  String nomorUnit = 'A3',
  required String ticketStatus,
  String? paymentStatus,
  String? paymentChannel,
  String? paymentType,
  String? midtransOrderId,
  String? transactionCode,
  num? grossAmount,
  String qrToken = '',
  required DateTime startAt,
  required DateTime endAt,
  DateTime? expiresAt,
  DateTime? issuedAt,
  DateTime? createdAt,
}) {
  return {
    'id': id,
    'bookingCode': bookingCode,
    'ruanganId': '7',
    'roomName': roomName,
    'jenisName': jenisName,
    'nomorUnit': nomorUnit,
    'ticketStatus': ticketStatus,
    'status': ticketStatus,
    'paymentStatus': paymentStatus,
    'paymentChannel': paymentChannel,
    'paymentType': paymentType,
    'grossAmount': grossAmount,
    'amount': grossAmount,
    'midtransOrderId': midtransOrderId,
    'transactionCode': transactionCode,
    'qrToken': qrToken,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'issuedAt': issuedAt?.toIso8601String(),
    'createdAt': (createdAt ?? startAt).toIso8601String(),
  };
}

void main() {
  test('Booking.fromApi enforces web status rules, QR eligibility, and WIB formatting', () {
    final now = DateTime.utc(2026, 12, 30, 5, 0); // 12.00 WIB

    final activeBelumCheckIn = Booking.fromApi(
      _bookingRow(
        id: '1',
        bookingCode: 'BK-001',
        roomName: 'Individual Desk',
        ticketStatus: 'belum_check_in',
        paymentStatus: 'berhasil',
        qrToken: 'qr-uuid-1',
        startAt: now.add(const Duration(hours: 2)),
        endAt: now.add(const Duration(hours: 4)),
      ),
      now: now,
    );
    expect(activeBelumCheckIn.status, 'Belum check-in');
    expect(activeBelumCheckIn.isActiveAt(now), isTrue);
    expect(activeBelumCheckIn.isHistoryAt(now), isFalse);
    expect(activeBelumCheckIn.canShowQrAt(now), isTrue);

    final activeCheckedIn = Booking.fromApi(
      _bookingRow(
        id: '2',
        bookingCode: 'BK-002',
        roomName: 'Discussion Room',
        ticketStatus: 'check_in',
        paymentStatus: 'berhasil',
        qrToken: 'qr-uuid-2',
        startAt: now.subtract(const Duration(minutes: 30)),
        endAt: now.add(const Duration(minutes: 30)),
      ),
      now: now,
    );
    expect(activeCheckedIn.status, 'Check-in');
    expect(activeCheckedIn.canShowQrAt(now), isTrue);

    // Passing endAt turns Check-in into Selesai and moves to History
    final afterEnd = now.add(const Duration(minutes: 31));
    expect(activeCheckedIn.effectiveStatusAt(afterEnd), 'Selesai');
    expect(activeCheckedIn.isActiveAt(afterEnd), isFalse);
    expect(activeCheckedIn.isHistoryAt(afterEnd), isTrue);
    expect(activeCheckedIn.canShowQrAt(afterEnd), isFalse);

    // Pending ticket with future expiresAt -> Pending, QR disabled
    final pendingWithExpiry = Booking.fromApi(
      _bookingRow(
        id: '3',
        bookingCode: 'BK-003',
        roomName: 'Meeting Room',
        ticketStatus: 'pending',
        paymentStatus: 'menunggu_pembayaran',
        expiresAt: DateTime.utc(2026, 12, 30, 5, 15), // 12.15 WIB
        qrToken: 'should-not-show',
        startAt: now.add(const Duration(hours: 3)),
        endAt: now.add(const Duration(hours: 5)),
      ),
      now: now,
    );
    expect(pendingWithExpiry.status, 'Pending');
    expect(pendingWithExpiry.isPendingAt(now), isTrue);
    expect(pendingWithExpiry.canShowQrAt(now), isFalse);
    expect(
      formatBatasBayarWib(pendingWithExpiry.expiresAt),
      'Bayar sebelum 30 Desember 2026 12.15 WIB',
    );

    // After expiresAt -> Kadaluwarsa, moves from Aktif to Riwayat
    final afterExpiry = DateTime.utc(2026, 12, 30, 5, 15);
    expect(pendingWithExpiry.effectiveStatusAt(afterExpiry), 'Kadaluwarsa');
    expect(pendingWithExpiry.isActiveAt(afterExpiry), isFalse);
    expect(pendingWithExpiry.isHistoryAt(afterExpiry), isTrue);

    // Pending booking created via POST /reservasi without transaksi (paymentStatus == null)
    final pendingNoTx = Booking.fromApi(
      _bookingRow(
        id: '4',
        bookingCode: 'BK-004',
        roomName: 'Study Room',
        ticketStatus: 'pending',
        paymentStatus: null,
        startAt: now.add(const Duration(hours: 1)),
        endAt: now.add(const Duration(hours: 2)),
      ),
      now: now,
    );
    expect(pendingNoTx.status, 'Pending');
    expect(pendingNoTx.grossAmount, isNull);
    expect(formatBatasBayarWib(pendingNoTx.expiresAt), '');
    expect(
      pendingNoTx.effectiveStatusAt(now.add(const Duration(hours: 2))),
      'Kadaluwarsa',
    );
  });

  test('TiketProvider separates Aktif vs Riwayat (Opsi B), filters/resets, and fetches detail', () async {
    final baseNow = DateTime.utc(2026, 12, 30, 5, 0);
    var fakeNow = baseNow;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/reservasi')) {
        return http.Response(
          jsonEncode({
            'data': [
              // Backend order: start_at DESC
              _bookingRow(
                id: '10',
                bookingCode: 'BK-10',
                roomName: 'Ruang Pending Jauh',
                nomorUnit: 'B1',
                ticketStatus: 'pending',
                paymentStatus: 'menunggu_pembayaran',
                expiresAt: baseNow.add(const Duration(minutes: 10)),
                startAt: baseNow.add(const Duration(days: 2)),
                endAt: baseNow.add(const Duration(days: 2, hours: 2)),
              ),
              _bookingRow(
                id: '11',
                bookingCode: 'BK-11',
                roomName: 'Ruang Dekat',
                nomorUnit: 'A3',
                ticketStatus: 'belum_check_in',
                paymentStatus: 'berhasil',
                qrToken: 'qr-11',
                startAt: baseNow.add(const Duration(hours: 2)),
                endAt: baseNow.add(const Duration(hours: 4)),
              ),
              _bookingRow(
                id: '12',
                bookingCode: 'BK-12',
                roomName: 'Ruang Sedang Checkin',
                nomorUnit: 'C2',
                ticketStatus: 'check_in',
                paymentStatus: 'berhasil',
                qrToken: 'qr-12',
                startAt: baseNow.subtract(const Duration(minutes: 20)),
                endAt: baseNow.add(const Duration(minutes: 40)),
              ),
              _bookingRow(
                id: '13',
                bookingCode: 'BK-13',
                roomName: 'Ruang Selesai',
                nomorUnit: 'MR01',
                ticketStatus: 'selesai',
                paymentStatus: 'berhasil',
                grossAmount: 100000,
                startAt: baseNow.subtract(const Duration(days: 1)),
                endAt: baseNow.subtract(const Duration(days: 1)).add(const Duration(hours: 2)),
              ),
              _bookingRow(
                id: '14',
                bookingCode: 'BK-14',
                roomName: 'Ruang Gagal',
                nomorUnit: 'DR01',
                ticketStatus: 'pending',
                paymentStatus: 'gagal',
                startAt: baseNow.subtract(const Duration(days: 2)),
                endAt: baseNow.subtract(const Duration(days: 2)).add(const Duration(hours: 1)),
              ),
              _bookingRow(
                id: '15',
                bookingCode: 'BK-15',
                roomName: 'Ruang Dibatalkan',
                nomorUnit: 'CR01',
                ticketStatus: 'pending',
                paymentStatus: 'dibatalkan',
                startAt: baseNow.subtract(const Duration(days: 3)),
                endAt: baseNow.subtract(const Duration(days: 3)).add(const Duration(hours: 1)),
              ),
              _bookingRow(
                id: '16',
                bookingCode: 'BK-16',
                roomName: 'Ruang Kadaluwarsa',
                nomorUnit: 'WR01',
                ticketStatus: 'kadaluwarsa',
                paymentStatus: 'kadaluwarsa',
                startAt: baseNow.subtract(const Duration(days: 4)),
                endAt: baseNow.subtract(const Duration(days: 4)).add(const Duration(hours: 1)),
              ),
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/reservasi/10')) {
        return http.Response(
          jsonEncode({
            'data': {
              'id': '10',
              'bookingCode': 'BK-10',
              'ruanganId': '7',
              'nomorUnit': 'B1',
              'ticketStatus': 'pending',
              'status': 'pending',
              'paymentStatus': 'menunggu_pembayaran',
              'paymentChannel': 'bca',
              'paymentType': 'bank_transfer',
              'transactionCode': 'TR-100',
              'midtransOrderId': 'TR-100-A2',
              'grossAmount': null,
              'expiresAt': baseNow.add(const Duration(minutes: 10)).toIso8601String(),
              'startAt': baseNow.add(const Duration(days: 2)).toIso8601String(),
              'endAt': baseNow.add(const Duration(days: 2, hours: 2)).toIso8601String(),
              'createdAt': baseNow.toIso8601String(),
              'room': {
                'id': '7',
                'name': 'Ruang Pending Jauh',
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
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    final provider = TiketProvider(
      api: _makeApi(client),
      nowProvider: () => fakeNow,
    );
    await provider.load();

    expect(provider.status, TiketLoadStatus.ready);
    expect(provider.hasTickets, isTrue);

    // Chip filter options must ONLY include Opsi B history statuses
    expect(TiketProvider.statusHistoryOptions, [
      'Semua Status',
      'Selesai',
      'Kadaluwarsa',
      'Gagal',
      'Dibatalkan',
    ]);

    // Active tab sorted by startAt ASC
    expect(
      provider.activeTickets.map((t) => t.id),
      ['BK-12', 'BK-11', 'BK-10'],
    );

    // History tab strictly contains non-active statuses in API order
    expect(
      provider.historyTickets.map((t) => t.id),
      ['BK-13', 'BK-14', 'BK-15', 'BK-16'],
    );
    expect(
      provider.historyTickets.map((t) => t.effectiveStatusAt(fakeNow)),
      ['Selesai', 'Gagal', 'Dibatalkan', 'Kadaluwarsa'],
    );

    // Filter by status & search
    provider.setStatusHistory('Dibatalkan');
    expect(provider.hasHistoryFilters, isTrue);
    expect(provider.filteredHistoryTickets.map((t) => t.id), ['BK-15']);

    // Setting an active-only status on history chip is ignored safely
    provider.setStatusHistory('Pending');
    expect(provider.statusHistory, 'Dibatalkan');

    provider.resetHistoryFilters();
    expect(provider.hasHistoryFilters, isFalse);
    expect(provider.filteredHistoryTickets.length, 4);

    provider.setSearchHistory('MR01');
    expect(provider.filteredHistoryTickets.map((t) => t.id), ['BK-13']);
    provider.resetHistoryFilters();

    // Advancing clock expires BK-10 and moves it to history dynamically
    fakeNow = fakeNow.add(const Duration(minutes: 10));
    expect(provider.activeTickets.map((t) => t.id), ['BK-12', 'BK-11']);
    expect(
      provider.historyTickets.map((t) => t.id),
      ['BK-10', 'BK-13', 'BK-14', 'BK-15', 'BK-16'],
    );

    // fetchDetail parses nested room, labels, subtotal fallback, and QR rules
    final detail = await provider.fetchDetail('10');
    expect(detail.orderIdLabel, 'TR-100-A2');
    expect(detail.booking.ruangan, 'Ruang Pending Jauh');
    expect(detail.jenisRuangan, 'Individual Desk');
    expect(detail.pricePerHour, 35000);
    expect(detail.capacityMax, 1);
    expect(detail.durationHours, 2);
    expect(detail.subtotalAmount, 70000);
    expect(detail.paymentMethodLabel, 'BCA Virtual Account');
    expect(detail.canShowQrAt(fakeNow), isFalse);
    expect(detail.showQrFailedImageAt(fakeNow), isTrue);
    expect(detail.qrDescriptionAt(fakeNow), contains('kadaluwarsa'));

    final stillPendingNow = fakeNow.subtract(const Duration(minutes: 5));
    expect(detail.showQrFailedImageAt(stillPendingNow), isTrue);
    expect(detail.qrDescriptionAt(stillPendingNow), contains('setelah pembayaran berhasil'));
  });

  test('TiketProvider exposes error state when GET /reservasi fails', () async {
    final client = _FakeClient(
      (request) async =>
          http.Response(jsonEncode({'message': 'Database gangguan'}), 500),
    );
    final provider = TiketProvider(api: _makeApi(client));
    await provider.load();

    expect(provider.status, TiketLoadStatus.error);
    expect(provider.errorMessage, 'Database gangguan');
    expect(provider.hasTickets, isFalse);
  });
}
