import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/auth/login_screen.dart';
import 'package:mobile/services/api_config.dart';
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

  setUp(() {
    storageData = <String, String>{};
    FlutterSecureStorage.setMockInitialValues(storageData);
    client = _FakeClient(
      (request) async => http.Response('{"message":"Gagal"}', 500),
    );
    authProvider = AuthProvider(
      apiService: ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      ),
    );
  });

  Widget buildScreen() {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: authProvider.api),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ],
      child: const MaterialApp(home: LoginScreen()),
    );
  }

  Future<void> fillAndSubmit(
    WidgetTester tester, {
    String email = 'wandy@example.com',
    String password = 'rahasia123',
  }) async {
    await tester.enterText(
      find.byType(TextField).at(0),
      email,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      password,
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
  }

  testWidgets('validates empty fields with exact messages', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildScreen());
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Email wajib diisi.'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi.'), findsOneWidget);
  });

  testWidgets('validates email format', (WidgetTester tester) async {
    await tester.pumpWidget(buildScreen());
    await fillAndSubmit(tester, email: 'bukan-email');

    expect(find.text('Format email tidak valid.'), findsOneWidget);
  });

  testWidgets('maps EMAIL_NOT_FOUND to email field', (
    WidgetTester tester,
  ) async {
    client = _FakeClient(
      (request) async => http.Response(
        jsonEncode({
          'message': 'Email belum terdaftar',
          'code': 'EMAIL_NOT_FOUND',
        }),
        404,
      ),
    );
    authProvider = AuthProvider(
      apiService: ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      ),
    );

    await tester.pumpWidget(buildScreen());
    await fillAndSubmit(tester);

    expect(find.text('Email belum terdaftar'), findsOneWidget);
  });

  testWidgets('maps WRONG_PASSWORD to password field', (
    WidgetTester tester,
  ) async {
    client = _FakeClient(
      (request) async => http.Response(
        jsonEncode({
          'message': 'Kata sandi anda salah',
          'code': 'WRONG_PASSWORD',
        }),
        401,
      ),
    );
    authProvider = AuthProvider(
      apiService: ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      ),
    );

    await tester.pumpWidget(buildScreen());
    await fillAndSubmit(tester);

    expect(find.text('Kata sandi anda salah'), findsOneWidget);
  });

  testWidgets('maps EMAIL_NOT_VERIFIED with verification link', (
    WidgetTester tester,
  ) async {
    client = _FakeClient(
      (request) async => http.Response(
        jsonEncode({
          'message':
              'Email belum diverifikasi, silakan verifikasi email terlebih dahulu',
          'code': 'EMAIL_NOT_VERIFIED',
        }),
        403,
      ),
    );
    authProvider = AuthProvider(
      apiService: ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      ),
    );

    await tester.pumpWidget(buildScreen());
    await fillAndSubmit(tester);

    expect(
      find.text(
        'Email belum diverifikasi, silakan verifikasi email terlebih dahulu',
      ),
      findsOneWidget,
    );
    expect(find.text('Verifikasi email sekarang'), findsOneWidget);
  });

  testWidgets('rejects admin account with clear message', (
    WidgetTester tester,
  ) async {
    client = _FakeClient((request) async {
      if (request.url.path.endsWith('/auth/logout')) {
        return http.Response('{"message":"Logout berhasil"}', 200);
      }
      return http.Response(
        jsonEncode({
          'message': 'Login berhasil',
          'user': {
            'id': '1',
            'name': 'Admin',
            'email': 'admin@meethink.com',
            'role': 'admin',
          },
          'accessToken': 'token-admin',
        }),
        200,
        headers: {'set-cookie': 'meethink_refresh=refresh-admin; Path=/api/auth'},
      );
    });
    authProvider = AuthProvider(
      apiService: ApiService(
        storage: const FlutterSecureStorage(),
        client: client,
      ),
    );

    await tester.pumpWidget(buildScreen());
    await fillAndSubmit(tester);

    expect(find.text(ApiConfig.adminLoginMessage), findsOneWidget);
    expect(storageData, isEmpty);
  });

  testWidgets('toggles password visibility', (WidgetTester tester) async {
    await tester.pumpWidget(buildScreen());

    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });

  testWidgets('fits 360px width without overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(buildScreen());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Selamat Datang!'), findsOneWidget);
    expect(tester.getSize(find.byType(TextField).first).height, 48);
    expect(tester.getSize(find.byType(FilledButton)).height, 48);
    expect(
      tester.getSize(
        find.ancestor(
          of: find.text('Lupa kata sandi'),
          matching: find.byType(InkWell),
        ),
      ).height,
      greaterThanOrEqualTo(48),
    );
  });
}
