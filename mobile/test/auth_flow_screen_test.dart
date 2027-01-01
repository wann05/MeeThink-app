import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/auth/login_screen.dart';
import 'package:mobile/screens/auth/register_screen.dart';
import 'package:mobile/screens/auth/verifikasi_email_screen.dart';
import 'package:mobile/services/api_service.dart';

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

void main() {
  late Map<String, String> storageData;
  late _FakeClient client;
  late AuthProvider authProvider;
  late List<http.BaseRequest> requests;

  setUp(() {
    storageData = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(storageData);
    requests = <http.BaseRequest>[];
    client = _FakeClient((request) async {
      requests.add(request);
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );
  });

  Widget wrap(Widget child) {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: authProvider.api),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ],
      child: MaterialApp(home: child),
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder, warnIfMissed: false);
    await tester.pump();
  }

  testWidgets('register success navigates to OTP screen', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/register')) {
        return http.Response(
          jsonEncode({
            'message': 'Registrasi berhasil, silakan cek email untuk kode OTP',
            'user': {'id': '1', 'name': 'Wandy', 'email': 'wandy@example.com', 'role': 'user'},
          }),
          201,
        );
      }
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const RegisterScreen()));
    await tester.enterText(find.byType(TextField).at(0), 'Wandy');
    await tester.enterText(find.byType(TextField).at(1), 'wandy@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(3), 'rahasia123');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Akunmu'), findsOneWidget);
    expect(find.textContaining('Kode verifikasi 6 digit'), findsOneWidget);
    expect(requests.where((r) => r.url.path.endsWith('/auth/register')).length, 1);
  });

  testWidgets('register maps EMAIL_TAKEN to email field', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({'message': 'Email sudah terdaftar', 'code': 'EMAIL_TAKEN'}),
        409,
      );
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const RegisterScreen()));
    await tester.enterText(find.byType(TextField).at(0), 'Wandy');
    await tester.enterText(find.byType(TextField).at(1), 'wandy@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(3), 'rahasia123');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Email sudah terdaftar'), findsOneWidget);
  });

  testWidgets('register submit disabled while in flight', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return http.Response(jsonEncode({'message': 'ok', 'user': {'id': '1', 'name': 'W', 'email': 'w@e.com', 'role': 'user'}}), 201);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const RegisterScreen()));
    await tester.enterText(find.byType(TextField).at(0), 'Wandy');
    await tester.enterText(find.byType(TextField).at(1), 'wandy@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(3), 'rahasia123');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pump();
    expect(find.text('Memproses...'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(requests.where((r) => r.url.path.endsWith('/auth/register')).length, 1);
  });

  testWidgets('forgot password flow verifies OTP then resets password', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/auth/forgot-password')) {
        return http.Response(jsonEncode({'message': 'ok', 'email': 'wandy@example.com', 'cooldownDetik': 60}), 200);
      }
      if (path.endsWith('/auth/verify-reset-otp')) {
        return http.Response(jsonEncode({'message': 'Kode OTP valid', 'email': 'wandy@example.com', 'valid': true}), 200);
      }
      if (path.endsWith('/auth/reset-password')) {
        return http.Response(jsonEncode({'message': 'Kata sandi berhasil diperbarui', 'email': 'wandy@example.com'}), 200);
      }
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const VerifikasiEmailScreen(mode: VerifikasiMode.reset)));
    await tester.enterText(find.byType(TextField).first, 'wandy@example.com');
    await tapVisible(tester, find.text('Kirim Kode OTP'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Kode OTP telah dikirim'), findsOneWidget);
    final otpFields = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(otpFields.at(i), '${i + 1}');
    }
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Lanjutkan'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Kata Sandi Baru'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'baru12345');
    await tester.enterText(find.byType(TextField).at(1), 'baru12345');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Simpan Kata Sandi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Kata sandi berhasil diperbarui.'), findsOneWidget);
    expect(requests.where((r) => r.url.path.endsWith('/auth/reset-password')).length, 1);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pumpAndSettle();
  });

  testWidgets('register OTP success with session goes to success screen then activates session', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/auth/verify-otp')) {
        return http.Response(
          jsonEncode({
            'message': 'Email berhasil diverifikasi',
            'emailVerified': true,
            'user': {'id': '1', 'name': 'Wandy', 'email': 'wandy@example.com', 'role': 'user'},
            'accessToken': 'token-123',
            'redirectTo': '/verifikasi-sukses',
          }),
          200,
          headers: {'set-cookie': 'meethink_refresh=refresh-123; Path=/api/auth'},
        );
      }
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const VerifikasiEmailScreen(
      mode: VerifikasiMode.register,
      initialEmail: 'wandy@example.com',
    )));

    final otpFields = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(otpFields.at(i), '1');
    }
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Verifikasi Akun'));
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Berhasil'), findsOneWidget);
    expect(find.textContaining('Dialihkan ke halaman utama dalam'), findsOneWidget);
    // verify-otp creates session on backend and mobile stores it; session is activated on success action
    expect(storageData['access_token'], 'token-123');
    expect(storageData['refresh_token'], 'refresh-123');
    expect(authProvider.status, isNot(AuthStatus.authenticated));

    await tapVisible(tester, find.widgetWithText(FilledButton, 'Kembali ke halaman utama'));
    await tester.pumpAndSettle();
    expect(authProvider.status, AuthStatus.authenticated);
  });

  testWidgets('login verification link opens register verification screen', (tester) async {
    client = _FakeClient((request) async {
      return http.Response(
        jsonEncode({
          'message': 'Email belum diverifikasi, silakan verifikasi email terlebih dahulu',
          'code': 'EMAIL_NOT_VERIFIED',
        }),
        403,
      );
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(wrap(const LoginScreen()));
    await tester.enterText(find.byType(TextField).at(0), 'wandy@example.com');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verifikasi email sekarang'));
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Akunmu'), findsOneWidget);
  });

  testWidgets('OTP register success navigates to Beranda and back does not return to OTP', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/auth/register')) {
        return http.Response(jsonEncode({'message': 'ok', 'user': {'id': '1', 'name': 'Wandy', 'email': 'wandy@example.com', 'role': 'user'}}), 201);
      }
      if (path.endsWith('/auth/verify-otp')) {
        return http.Response(
          jsonEncode({
            'message': 'Email berhasil diverifikasi',
            'emailVerified': true,
            'user': {'id': '1', 'name': 'Wandy', 'email': 'wandy@example.com', 'role': 'user'},
            'accessToken': 'token-123',
            'redirectTo': '/verifikasi-sukses',
          }),
          200,
          headers: {'set-cookie': 'meethink_refresh=refresh-123; Path=/api/auth'},
        );
      }
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiService>.value(value: authProvider.api),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: MaterialApp(
          home: Consumer<AuthProvider>(
            builder: (context, auth, _) {
              if (auth.status == AuthStatus.authenticated) {
                return const Scaffold(body: Text('BERANDA_MOCK'));
              }
              return const LoginScreen();
            },
          ),
        ),
      ),
    );

    await tapVisible(tester, find.text('Daftar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Wandy');
    await tester.enterText(find.byType(TextField).at(1), 'wandy@example.com');
    await tester.enterText(find.byType(TextField).at(2), 'rahasia123');
    await tester.enterText(find.byType(TextField).at(3), 'rahasia123');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Daftar'));
    await tester.pumpAndSettle();

    final otpFields = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(otpFields.at(i), '1');
    }
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Verifikasi Akun'));
    await tester.pumpAndSettle();

    expect(find.text('Verifikasi Berhasil'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Kembali ke halaman utama'));
    await tester.pumpAndSettle();

    expect(find.text('BERANDA_MOCK'), findsOneWidget);
    expect(find.text('Verifikasi Berhasil'), findsNothing);
    expect(find.text('Verifikasi Akunmu'), findsNothing);
    expect(find.byType(LoginScreen), findsNothing);

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isFalse);
    expect(find.text('BERANDA_MOCK'), findsOneWidget);
  });

  testWidgets('OTP success countdown redirects to Beranda', (tester) async {
    client = _FakeClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/auth/verify-otp')) {
        return http.Response(
          jsonEncode({
            'message': 'Email berhasil diverifikasi',
            'emailVerified': true,
            'user': {'id': '1', 'name': 'Wandy', 'email': 'wandy@example.com', 'role': 'user'},
            'accessToken': 'token-123',
            'redirectTo': '/verifikasi-sukses',
          }),
          200,
          headers: {'set-cookie': 'meethink_refresh=refresh-123; Path=/api/auth'},
        );
      }
      return http.Response('{"message":"Unhandled"}', 500);
    });
    authProvider = AuthProvider(
      apiService: ApiService(storage: const FlutterSecureStorage(), client: client),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiService>.value(value: authProvider.api),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: MaterialApp(
          home: Consumer<AuthProvider>(
            builder: (context, auth, _) {
              if (auth.status == AuthStatus.authenticated) {
                return const Scaffold(body: Text('BERANDA_MOCK'));
              }
              return const VerifikasiEmailScreen(mode: VerifikasiMode.register, initialEmail: 'wandy@example.com');
            },
          ),
        ),
      ),
    );

    final otpFields = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(otpFields.at(i), '1');
    }
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Verifikasi Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Verifikasi Berhasil'), findsOneWidget);

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(find.text('BERANDA_MOCK'), findsOneWidget);
    expect(find.text('Verifikasi Berhasil'), findsNothing);
  });
}
