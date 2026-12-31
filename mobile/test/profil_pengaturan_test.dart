import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/profil/profil_screen.dart';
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

Map<String, String> _seedStorage() {
  final storage = <String, String>{
    ApiService.accessTokenKey: 'access-old',
    ApiService.refreshTokenKey: 'refresh-old',
    ApiService.userKey: jsonEncode({
      'id': '1',
      'name': 'Wandy',
      'email': 'old@example.com',
      'phone': '08123456789',
      'role': 'user',
    }),
  };
  FlutterSecureStorage.setMockInitialValues(storage);
  return storage;
}

http.Response _meResponse({String email = 'old@example.com'}) {
  return http.Response(
    jsonEncode({
      'user': {
        'id': '1',
        'name': 'Wandy',
        'email': email,
        'phone': '08123456789',
        'joinedAt': '2026-01-15T10:30:00Z',
        'role': 'user',
      },
    }),
    200,
  );
}

http.Response _refreshResponse() {
  return http.Response(
    jsonEncode({
      'user': {
        'id': '1',
        'name': 'Wandy',
        'email': 'old@example.com',
        'phone': '08123456789',
        'role': 'user',
      },
      'accessToken': 'access-refreshed',
    }),
    200,
  );
}

Widget _buildProfil(ApiService api, AuthProvider auth) {
  return MultiProvider(
    providers: [
      Provider<ApiService>.value(value: api),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
    ],
    child: MaterialApp(
      theme: AppTheme.theme,
      home: const ProfilScreen(),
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
    'Ubah Password handles validation, 401 WRONG_PASSWORD without logout, and success',
    (WidgetTester tester) async {
      final storage = _seedStorage();
      var wrongAttempt = true;

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _refreshResponse();
        }
        if (request.url.path.endsWith('/auth/me')) {
          return _meResponse();
        }
        if (request.url.path.endsWith('/auth/change-password')) {
          if (wrongAttempt) {
            return http.Response(
              jsonEncode({
                'message': 'Password lama salah',
                'code': 'WRONG_PASSWORD',
              }),
              401,
            );
          }
          return http.Response(
            jsonEncode({'message': 'Password berhasil diperbarui'}),
            200,
          );
        }
        throw StateError('Unexpected ${request.method} ${request.url}');
      });

      final api = ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      );
      final auth = AuthProvider(apiService: api);
      await auth.restoreSession();
      final refreshesBefore = client.countPath('/auth/refresh');

      await tester.pumpWidget(_buildProfil(api, auth));
      await tester.pumpAndSettle();

      await _tapVisible(
        tester,
        find.byKey(const Key('profil-ubah-password-tile')),
      );
      await tester.pumpAndSettle();

      // Wrong old password -> inline error, NO refresh, NO logout
      await tester.enterText(
        find.byKey(const Key('old-password-field')),
        'salah123',
      );
      await tester.enterText(
        find.byKey(const Key('new-password-field')),
        'baru12345',
      );
      await tester.enterText(
        find.byKey(const Key('confirm-password-field')),
        'baru12345',
      );
      await tester.tap(find.byKey(const Key('submit-change-password-button')));
      await tester.pumpAndSettle();

      expect(find.text('Password lama salah'), findsOneWidget);
      expect(client.countPath('/auth/refresh'), refreshesBefore);
      expect(auth.status, AuthStatus.authenticated);
      expect(storage[ApiService.accessTokenKey], isNotNull);

      // Success attempt -> keeps session authenticated
      wrongAttempt = false;
      await tester.enterText(
        find.byKey(const Key('old-password-field')),
        'benar123',
      );
      await tester.enterText(
        find.byKey(const Key('new-password-field')),
        'baru12345',
      );
      await tester.enterText(
        find.byKey(const Key('confirm-password-field')),
        'baru12345',
      );
      await tester.tap(find.byKey(const Key('submit-change-password-button')));
      await tester.pumpAndSettle();

      expect(find.text('Password berhasil diperbarui.'), findsOneWidget);
      expect(auth.status, AuthStatus.authenticated);
      expect(client.countPath('/auth/change-password', method: 'POST'), 2);
    },
  );

  testWidgets(
    'Ubah Email runs 2-step OTP, handles INVALID_OTP, and saves new tokens/user',
    (WidgetTester tester) async {
      final storage = _seedStorage();
      var invalidOtp = true;

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _refreshResponse();
        }
        if (request.url.path.endsWith('/auth/me')) {
          return _meResponse();
        }
        if (request.url.path.endsWith('/auth/request-email-change')) {
          return http.Response(jsonEncode({'message': 'OTP dikirim'}), 200);
        }
        if (request.url.path.endsWith('/auth/confirm-email-change')) {
          if (invalidOtp) {
            return http.Response(
              jsonEncode({'message': 'OTP tidak valid', 'code': 'INVALID_OTP'}),
              400,
            );
          }
          return http.Response(
            jsonEncode({
              'message': 'Email diperbarui',
              'email': 'new@example.com',
              'accessToken': 'access-email-baru',
              'user': {
                'id': '1',
                'name': 'Wandy',
                'email': 'new@example.com',
                'phone': '08123456789',
                'role': 'user',
              },
            }),
            200,
            headers: {
              'set-cookie':
                  'meethink_refresh=refresh-email-baru; Path=/; HttpOnly',
            },
          );
        }
        throw StateError('Unexpected ${request.method} ${request.url}');
      });

      final api = ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      );
      final auth = AuthProvider(apiService: api);
      await auth.restoreSession();

      await tester.pumpWidget(_buildProfil(api, auth));
      await tester.pumpAndSettle();

      await _tapVisible(tester, find.byKey(const Key('profil-ubah-email-tile')));
      await tester.pumpAndSettle();

      // Step 1: send OTP
      await tester.enterText(
        find.byKey(const Key('new-email-field')),
        'new@example.com',
      );
      await tester.tap(find.byKey(const Key('send-email-otp-button')));
      await tester.pumpAndSettle();

      expect(client.countPath('/auth/request-email-change', method: 'POST'), 1);
      expect(
        find.text('Kode OTP telah dikirim ke new@example.com.'),
        findsOneWidget,
      );

      // Step 2: invalid OTP
      await tester.enterText(find.byKey(const Key('email-otp-field')), '000000');
      await tester.tap(find.byKey(const Key('confirm-email-otp-button')));
      await tester.pumpAndSettle();
      expect(find.text('OTP tidak valid'), findsOneWidget);

      // Step 2: valid OTP -> updates token, refresh cookie, and displayed email
      invalidOtp = false;
      await tester.enterText(find.byKey(const Key('email-otp-field')), '123456');
      await tester.tap(find.byKey(const Key('confirm-email-otp-button')));
      await tester.pumpAndSettle();

      expect(storage[ApiService.accessTokenKey], 'access-email-baru');
      expect(storage[ApiService.refreshTokenKey], 'refresh-email-baru');
      expect(auth.user?.email, 'new@example.com');
      expect(find.text('new@example.com'), findsOneWidget);
    },
  );

  testWidgets(
    'Hapus Akun requires confirmation before DELETE /auth/account and clears session',
    (WidgetTester tester) async {
      final storage = _seedStorage();

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _refreshResponse();
        }
        if (request.url.path.endsWith('/auth/me')) {
          return _meResponse();
        }
        if (request.url.path.endsWith('/auth/account') &&
            request.method == 'DELETE') {
          return http.Response(jsonEncode({'message': 'Akun dihapus'}), 200);
        }
        throw StateError('Unexpected ${request.method} ${request.url}');
      });

      final api = ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      );
      final auth = AuthProvider(apiService: api);
      await auth.restoreSession();

      await tester.pumpWidget(_buildProfil(api, auth));
      await tester.pumpAndSettle();

      // Open dialog then cancel -> no DELETE sent
      await _tapVisible(
        tester,
        find.byKey(const Key('profil-hapus-akun-button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hapus Akun?'), findsOneWidget);
      expect(client.countPath('/auth/account', method: 'DELETE'), 0);

      await tester.tap(find.byKey(const Key('cancel-hapus-akun-button')));
      await tester.pumpAndSettle();
      expect(client.countPath('/auth/account', method: 'DELETE'), 0);
      expect(auth.status, AuthStatus.authenticated);

      // Re-open and confirm -> DELETE sent, storage cleared, unauthenticated
      await _tapVisible(
        tester,
        find.byKey(const Key('profil-hapus-akun-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-hapus-akun-button')));
      await tester.pumpAndSettle();

      expect(client.countPath('/auth/account', method: 'DELETE'), 1);
      expect(storage, isEmpty);
      expect(auth.status, AuthStatus.unauthenticated);
    },
  );

  testWidgets('Pusat Bantuan opens support info and FAQ without backend calls', (
    WidgetTester tester,
  ) async {
    _seedStorage();
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        return _refreshResponse();
      }
      if (request.url.path.endsWith('/auth/me')) {
        return _meResponse();
      }
      throw StateError('Unexpected ${request.method} ${request.url}');
    });

    final api = ApiService(
      storage: const FlutterSecureStorage(),
      client: client,
    );
    final auth = AuthProvider(apiService: api);
    await auth.restoreSession();

    await tester.pumpWidget(_buildProfil(api, auth));
    await tester.pumpAndSettle();

    final countBefore = client.requests.length;
    await _tapVisible(
      tester,
      find.byKey(const Key('profil-pusat-bantuan-tile')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pusat Bantuan'), findsWidgets);
    expect(find.text('supportmeethink@gmail.com'), findsOneWidget);
    expect(find.text('+62 813 6331 4897'), findsOneWidget);
    expect(find.text('Berapa lama batas waktu pembayaran?'), findsOneWidget);
    expect(client.requests.length, countBefore);
  });
}
