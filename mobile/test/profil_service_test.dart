import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/auth_service.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  int refreshCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    http.Response response;
    if (request.url.path.endsWith('/auth/refresh')) {
      refreshCount++;
    }
    response = await _handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

void _seedSession(Map<String, String> storage) {
  FlutterSecureStorage.setMockInitialValues(storage);
  storage[ApiService.accessTokenKey] = 'access-old';
  storage[ApiService.refreshTokenKey] = 'refresh-old';
  storage[ApiService.userKey] = jsonEncode({
    'id': '1',
    'name': 'Wandy',
    'email': 'old@example.com',
    'phone': '08123',
    'role': 'user',
  });
}

void main() {
  group('Profil/AuthService stage 1', () {
    test('getMe maps profile fields and updates stored user', () async {
      final storage = <String, String>{};
      _seedSession(storage);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': '1',
                'name': 'Wandy Baru',
                'email': 'wandy@example.com',
                'phone': '08123456789',
                'photo_url': 'https://img.test/foto.webp',
                'created_at': '2026-01-01T00:00:00.000Z',
                'role': 'user',
              },
            }),
            200,
          );
        }
        throw StateError('unexpected ${request.url}');
      });
      final api = ApiService(storage: const FlutterSecureStorage(), client: client);
      final service = AuthService(api);

      final user = await service.getMe();

      expect(user.name, 'Wandy Baru');
      expect(user.profilePicture, 'https://img.test/foto.webp');
      expect(user.joinedAt, '2026-01-01T00:00:00.000Z');
      expect(storage[ApiService.userKey], contains('Wandy Baru'));
      expect(client.refreshCount, 0);
    });

    test('changePassword WRONG_PASSWORD does not refresh/logout session', () async {
      final storage = <String, String>{};
      _seedSession(storage);
      var refreshHit = false;
      var rejected = false;
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/change-password')) {
          return http.Response(
            jsonEncode({'message': 'Password lama salah', 'code': 'WRONG_PASSWORD'}),
            401,
          );
        }
        if (request.url.path.endsWith('/auth/refresh')) {
          refreshHit = true;
          return http.Response(jsonEncode({'message': 'should not refresh'}), 200);
        }
        throw StateError('unexpected ${request.url}');
      });
      final api = ApiService(storage: const FlutterSecureStorage(), client: client)
        ..onSessionRejected = () {
          rejected = true;
        };
      final service = AuthService(api);

      await expectLater(
        () => service.changePassword(
          oldPassword: 'salah',
          newPassword: 'Baru12345',
          confirmPassword: 'Baru12345',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'WRONG_PASSWORD')
              .having((e) => e.status, 'status', 401),
        ),
      );

      expect(refreshHit, isFalse);
      expect(rejected, isFalse);
      expect(storage[ApiService.accessTokenKey], 'access-old');
      expect(storage[ApiService.refreshTokenKey], 'refresh-old');
      expect(storage[ApiService.userKey], contains('old@example.com'));
    });

    test('confirmEmailChange stores new access token, refresh cookie, and user', () async {
      final storage = <String, String>{};
      _seedSession(storage);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/confirm-email-change')) {
          return http.Response(
            jsonEncode({
              'message': 'Email berhasil diperbarui',
              'email': 'new@example.com',
              'user': {
                'id': '1',
                'name': 'Wandy',
                'email': 'new@example.com',
                'phone': '08123',
                'role': 'user',
              },
              'accessToken': 'access-new',
            }),
            200,
            headers: {'set-cookie': 'meethink_refresh=refresh-new; Path=/api/auth'},
          );
        }
        throw StateError('unexpected ${request.url}');
      });
      final api = ApiService(storage: const FlutterSecureStorage(), client: client);
      final service = AuthService(api);

      final user = await service.confirmEmailChange('123456');

      expect(user.email, 'new@example.com');
      expect(storage[ApiService.accessTokenKey], 'access-new');
      expect(storage[ApiService.refreshTokenKey], 'refresh-new');
      expect(storage[ApiService.userKey], contains('new@example.com'));
    });

    test('deleteAccount clears secure storage after success', () async {
      final storage = <String, String>{};
      _seedSession(storage);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/account')) {
          return http.Response(jsonEncode({'message': 'Akun dihapus'}), 200);
        }
        throw StateError('unexpected ${request.url}');
      });
      final api = ApiService(storage: const FlutterSecureStorage(), client: client);
      final service = AuthService(api);

      await service.deleteAccount();

      expect(storage, isEmpty);
    });

    test('getMyTransaksi maps transaction list', () async {
      final storage = <String, String>{};
      _seedSession(storage);
      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/transaksi/saya')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'TRX-001',
                  'tanggal': '2026-12-31T10:00:00.000Z',
                  'jenis': 'Booking Ruangan',
                  'metode': 'QRIS',
                  'status': 'Berhasil',
                  'total': 50000,
                  'kodeSumber': 'MT-BOOKING-1',
                  'booking': {
                    'kode': 'BKG-001',
                    'ruangan': 'Ruang A',
                    'tanggalPenggunaan': '31 Des 2026',
                    'mulai': '10:00',
                    'selesai': '12:00',
                    'durasi': '2 jam',
                  },
                },
                {
                  'id': 'TRX-002',
                  'tanggal': '2026-12-31T11:00:00.000Z',
                  'jenis': 'Mee Food',
                  'metode': 'QRIS',
                  'status': 'Menunggu Pembayaran',
                  'total': 30000,
                  'kodeSumber': 'MT-MEEFOOD-2',
                  'pesanan': {
                    'kode': 'MF-002',
                    'meja': 'A1',
                    'items': [
                      {'nama': 'Nasi Goreng', 'jumlah': 1, 'harga': 30000},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }
        throw StateError('unexpected ${request.url}');
      });
      final api = ApiService(storage: const FlutterSecureStorage(), client: client);
      final service = AuthService(api);

      final items = await service.getMyTransaksi();

      expect(items, hasLength(2));
      expect(items.first.isTiket, isTrue);
      expect(items.first.booking?.kode, 'BKG-001');
      expect(items.last.isMeeFood, isTrue);
      expect(items.last.pesanan?.items.first.nama, 'Nasi Goreng');
    });
  });
}
