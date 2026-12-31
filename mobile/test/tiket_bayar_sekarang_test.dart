import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<({String method, Uri url, Map<String, dynamic>? body})> requests = [];

  int count(String method, String pathSuffix) => requests
      .where((r) => r.method == method && r.url.path.endsWith(pathSuffix))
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

Map<String, dynamic> _pendingBookingRow({String? expiresAt}) {
  final now = DateTime.now().toUtc();
  return {
    'id': '10',
    'bookingCode': 'BK-PENDING',
    'ruanganId': '5',
    'roomName': 'Ruang Pending',
    'jenisName': 'Individual Desk',
    'nomorUnit': 'P1',
    'ticketStatus': 'pending',
    'status': 'pending',
    'paymentStatus': 'menunggu_pembayaran',
    'paymentChannel': '',
    'paymentType': '',
    'grossAmount': 60000,
    'amount': 60000,
    'qrToken': '',
    'startAt': now.add(const Duration(days: 2)).toIso8601String(),
    'endAt': now.add(const Duration(days: 2, hours: 2)).toIso8601String(),
    'expiresAt':
        expiresAt ?? now.add(const Duration(minutes: 15)).toIso8601String(),
    'createdAt': now.toIso8601String(),
  };
}

void main() {
  testWidgets(
    'Bayar Sekarang does not POST /reservasi, does not auto-charge, handles 410',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final client = _FakeClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/refresh')) {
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
        if (path.endsWith('/reservasi') && request.method == 'GET') {
          return http.Response(
            jsonEncode({'data': [_pendingBookingRow()]}),
            200,
          );
        }
        if (path.contains('/reservasi/10') && request.method == 'GET') {
          return http.Response(jsonEncode({'data': _pendingBookingRow()}), 200);
        }
        if (path.endsWith('/transaksi/saya')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (path.endsWith('/ruangan')) {
          return http.Response(jsonEncode({'data': const []}), 200);
        }
        if (path.endsWith('/pembayaran/metode')) {
          return http.Response(
            jsonEncode({
              'data': [
                {'id': 'bca', 'name': 'BCA Virtual Account', 'type': 'bank'},
                {'id': 'qris', 'name': 'QRIS', 'type': 'qris'},
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/pembayaran/charge') && request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'message': 'Waktu reservasi sudah lewat',
              'code': 'RESERVATION_TIME_PASSED',
            }),
            410,
          );
        }
        if (path.contains('/pembayaran/') && path.endsWith('/status')) {
          return http.Response(
            jsonEncode({
              'data': {
                'midtransOrderId': 'TR-1',
                'paymentStatus': 'menunggu_pembayaran',
                'grossAmount': 60000,
                'expiresAt': DateTime.now()
                    .toUtc()
                    .add(const Duration(minutes: 10))
                    .toIso8601String(),
                'bookingId': '10',
                'ticketActive': false,
              },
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
          child: MaterialApp(theme: AppTheme.theme, home: const MainScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tiket').last);
      await tester.pumpAndSettle();

      expect(find.text('Ruang Pending'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pay-ticket-10')));
      await tester.pumpAndSettle();

      expect(client.count('POST', '/reservasi'), 0);
      expect(client.count('POST', '/pembayaran/charge'), 0);
      expect(find.text('Metode Pembayaran'), findsWidgets);
      expect(find.byKey(const Key('pay-button')), findsOneWidget);

      await tester.tap(find.text('BCA Virtual Account'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('pay-button')));
      await tester.pumpAndSettle();

      expect(client.count('POST', '/reservasi'), 0);
      expect(client.count('POST', '/pembayaran/charge'), 1);
      expect(find.byKey(const Key('pay-button')), findsNothing);
    },
  );
}
