import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/models/ruangan.dart';
import 'package:mobile/providers/auth_provider.dart';
import 'package:mobile/screens/main_screen.dart';
import 'package:mobile/screens/ruangan/detail_pesanan_screen.dart';
import 'package:mobile/screens/ruangan/detail_ruangan_screen.dart';
import 'package:mobile/screens/ruangan/tinjauan_pesanan_screen.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/theme/app_theme.dart';
import 'package:mobile/utils/jadwal.dart';
import 'package:mobile/widgets/denah_ruangan.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  final List<Uri> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    final response = await _handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

Map<String, dynamic> _roomJson({
  String id = '7',
  String name = 'Ruang Individual A',
  String jenisId = '1',
  String jenisName = 'Individual Desk',
  int capacity = 43,
  int price = 60000,
  String status = 'tersedia',
}) {
  return {
    'id': id,
    'name': name,
    'caption': 'Ruang nyaman untuk fokus',
    'description': 'Dilengkapi meja ergonomis.',
    'capacity_max': capacity,
    'price_per_hour': price,
    'status': status,
    'category_id': '1',
    'category_name': 'Fokus',
    'jenis_id': jenisId,
    'jenis_name': jenisName,
    'fasilitas': [
      {'id': '1', 'name': 'Free Wi-Fi', 'icon': 'wifi'},
    ],
    'photos': const [],
    'aturan_penggunaan': [
      {'id': '1', 'aturan': 'Jaga ketenangan', 'jenis_id': jenisId},
    ],
  };
}

Ruangan _sampleRoom({
  String id = '7',
  String name = 'Ruang Individual A',
  String jenisId = '1',
  String jenisName = 'Individual Desk',
  int capacity = 43,
  int price = 60000,
  String status = 'tersedia',
}) {
  return Ruangan.fromApi(
    _roomJson(
      id: id,
      name: name,
      jenisId: jenisId,
      jenisName: jenisName,
      capacity: capacity,
      price: price,
      status: status,
    ),
  );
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

Widget _buildScreen({
  required Ruangan room,
  required ApiService api,
  required FutureOr<void> Function(DetailPesananResult) onLanjutkan,
  DateTime? now,
}) {
  return Provider<ApiService>.value(
    value: api,
    child: MaterialApp(
      theme: AppTheme.theme,
      home: DetailPesananScreen(
        room: room,
        now: now ?? DateTime.utc(2026, 12, 30, 3, 0), // 10:00 WIB
        onLanjutkan: onLanjutkan,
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
  test('jadwalAwal and sesuaikanSaatGantiTanggal enforce WIB business rules', () {
    // 06:30 WIB -> today 08:00 - 10:00
    final pagi = jadwalAwal(DateTime.utc(2026, 12, 29, 23, 30));
    expect(pagi.date, DateTime(2026, 12, 30));
    expect(pagi.startTime, '08:00');
    expect(pagi.endTime, '10:00');

    // 10:15 WIB -> today 11:00 - 13:00
    final siang = jadwalAwal(DateTime.utc(2026, 12, 30, 3, 15));
    expect(siang.date, DateTime(2026, 12, 30));
    expect(siang.startTime, '11:00');
    expect(siang.endTime, '13:00');

    // 21:30 WIB -> tomorrow 08:00 - 10:00
    final malam = jadwalAwal(DateTime.utc(2026, 12, 30, 14, 30));
    expect(malam.date, DateTime(2026, 12, 31));
    expect(malam.startTime, '08:00');
    expect(malam.endTime, '10:00');

    // Changing back to today adjusts past startTime to minStartHour
    final kembaliHariIni = sesuaikanSaatGantiTanggal(
      nextDate: DateTime(2026, 12, 30),
      startTime: '08:00',
      endTime: '10:00',
      now: DateTime.utc(2026, 12, 30, 6, 0), // 13:00 WIB
    );
    expect(kembaliHariIni.date, DateTime(2026, 12, 30));
    expect(kembaliHariIni.startTime, '14:00');
    expect(kembaliHariIni.endTime, '16:00');
  });

  testWidgets('renders DetailPesananScreen with LangkahPemesanan at 360px', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({
            'data': {
              'occupiedUnitCodes': ['A1', 'A2'],
            },
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(
          jsonEncode({
            'data': {
              'catatan_pembayaran': ['Bayar tepat waktu.'],
              'catatan_penggunaan': ['Gunakan kursi sesuai pesanan.'],
            },
          }),
          200,
        );
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      _buildScreen(room: _sampleRoom(), api: api, onLanjutkan: (_) {}),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(LangkahPemesanan), findsOneWidget);
    expect(find.text('Detail Pesanan'), findsWidgets);
    expect(find.text('Tinjauan'), findsOneWidget);
    expect(find.text('Pilih Metode Bayar'), findsOneWidget);
    expect(find.text('Ruang Individual A'), findsOneWidget);
    expect(find.text('Individual Desk'), findsOneWidget);
    expect(find.text('30/12/2026'), findsWidgets);
    expect(find.text('11:00'), findsOneWidget);
    expect(find.text('13:00'), findsOneWidget);

    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pump();
    expect(find.text('Bayar tepat waktu.'), findsOneWidget);
    expect(find.text('Gunakan kursi sesuai pesanan.'), findsOneWidget);

    final continueButton = tester.widget<FilledButton>(
      find.byType(FilledButton),
    );
    expect(continueButton.onPressed, isNull);
  });

  testWidgets('loads occupied seats from ketersediaan and blocks selection', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/ketersediaan')) {
        expect(request.url.queryParameters['date'], '2026-12-30');
        expect(request.url.queryParameters['startTime'], '11:00');
        expect(request.url.queryParameters['endTime'], '13:00');
        return http.Response(
          jsonEncode({
            'data': {
              'occupiedUnitCodes': ['A1', 'A2', 'B1'],
            },
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response('{"message":"gagal"}', 500);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      _buildScreen(room: _sampleRoom(), api: api, onLanjutkan: (_) {}),
    );
    await tester.pumpAndSettle();

    // Fallback notes remain visible if /catatan-reservasi fails
    expect(
      find.text('Pemesanan yang sudah dikonfirmasi tidak dapat dibatalkan.'),
      findsOneWidget,
    );

    // Tapping occupied seat A1 must not select it
    await _tapVisible(tester, find.text('A1'));
    await tester.pump();

    var continueButton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(continueButton.onPressed, isNull);

    // Tapping available seat A3 selects it and enables Lanjutkan
    await _tapVisible(tester, find.text('A3'));
    await tester.pump();

    continueButton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(continueButton.onPressed, isNotNull);
    expect(find.text('Rp 120.000'), findsOneWidget);
  });

  testWidgets(
    'keeps selected seat across schedule change unless it becomes occupied',
    (WidgetTester tester) async {
      final occupiedBySlot = <String, List<String>>{
        '11:00-13:00': ['A1'],
        '14:00-15:00': ['A1', 'B2'],
        '15:00-16:00': ['A3'],
        '15:00-17:00': ['A3'],
      };

      final client = _FakeClient((request) async {
        if (request.url.path.endsWith('/ketersediaan')) {
          final key =
              '${request.url.queryParameters['startTime']}-'
              '${request.url.queryParameters['endTime']}';
          return http.Response(
            jsonEncode({
              'data': {'occupiedUnitCodes': occupiedBySlot[key] ?? []},
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/catatan-reservasi')) {
          return http.Response(jsonEncode({'data': {}}), 200);
        }
        throw StateError('Unexpected request: ${request.url}');
      });
      final api = _makeApi(client);

      DetailPesananResult? submitted;
      await tester.pumpWidget(
        _buildScreen(
          room: _sampleRoom(),
          api: api,
          onLanjutkan: (result) => submitted = result,
        ),
      );
      await tester.pumpAndSettle();

      // Select A3
      await _tapVisible(tester, find.text('A3'));
      await tester.pump();

      // Change start time to 14:00 -> end time advances from 13:00 to 15:00
      await _tapVisible(tester, find.text('11:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('14:00').last);
      await tester.pumpAndSettle();

      expect(find.text('14:00'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
      expect(find.text('1 jam'), findsOneWidget);
      expect(find.text('Rp 60.000'), findsOneWidget);

      // A3 is NOT occupied in 14:00-15:00, so selection MUST remain A3!
      var continueButton = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );
      expect(continueButton.onPressed, isNotNull);

      // Change start time to 15:00 -> end time advances to 16:00 where A3 is occupied
      await _tapVisible(tester, find.text('14:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15:00').last);
      await tester.pumpAndSettle();

      // A3 IS occupied in 15:00-16:00, so selection MUST be cleared
      continueButton = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(continueButton.onPressed, isNull);

      // Pick another available seat B1 and change end time to 17:00
      await _tapVisible(tester, find.text('B1'));
      await tester.pump();

      await _tapVisible(tester, find.text('16:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('17:00').last);
      await tester.pumpAndSettle();

      expect(find.text('2 jam'), findsOneWidget);
      expect(find.text('Rp 120.000'), findsOneWidget);

      await _tapVisible(tester, find.text('Lanjutkan'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.date, '2026-12-30');
      expect(submitted!.startTime, '15:00');
      expect(submitted!.endTime, '17:00');
      expect(submitted!.duration, 2);
      expect(submitted!.selectedSeat, 'B1');
      expect(submitted!.total, 120000);
    },
  );

  testWidgets('date picker disables past dates and queries new availability', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({'data': {'occupiedUnitCodes': []}}),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      _buildScreen(room: _sampleRoom(), api: api, onLanjutkan: (_) {}),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.byKey(const Key('date-picker-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('31'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('31/12/2026'), findsWidgets);
    expect(
      client.requests.any(
        (uri) =>
            uri.path.endsWith('/ketersediaan') &&
            uri.queryParameters['date'] == '2026-12-31',
      ),
      isTrue,
    );
  });

  testWidgets('renders study room map and unknown type fallback cleanly', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({
            'data': {
              'occupiedUnitCodes': ['SR01'],
            },
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      _buildScreen(
        room: _sampleRoom(
          name: 'Ruang Study A',
          jenisId: '2',
          jenisName: 'Study Room',
          capacity: 4,
        ),
        api: api,
        onLanjutkan: (_) {},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SR01'), findsOneWidget);
    expect(find.text('SR02'), findsOneWidget);

    // Tapping occupied SR01 keeps button disabled; SR02 enables it
    await _tapVisible(tester, find.text('SR01'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await _tapVisible(tester, find.text('SR02'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    // Unknown type fallback
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          body: DenahRuanganWidget(
            room: _sampleRoom(jenisId: '99', jenisName: 'Lainnya'),
            onSeatSelected: (_) {},
            occupiedCodes: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Denah untuk jenis ruangan ini belum tersedia.'),
      findsOneWidget,
    );
  });

  testWidgets('prevents double tap on Lanjutkan while async callback is pending', (
    WidgetTester tester,
  ) async {
    final completer = Completer<void>();
    var calls = 0;

    final client = _FakeClient((request) async {
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({'data': {'occupiedUnitCodes': []}}),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
    });
    final api = _makeApi(client);

    await tester.pumpWidget(
      _buildScreen(
        room: _sampleRoom(),
        api: api,
        onLanjutkan: (_) async {
          calls++;
          await completer.future;
        },
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('A3'));
    await tester.pump();

    await _tapVisible(tester, find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(calls, 1);
    expect(find.text('Menyiapkan...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.text('Lanjutkan'), findsOneWidget);
  });

  testWidgets('navigates from MainScreen Ruangan -> Detail -> DetailPesananScreen', (
    WidgetTester tester,
  ) async {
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
          request.url.path.endsWith('/transaksi/saya')) {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.url.path.endsWith('/ruangan')) {
        return http.Response(
          jsonEncode({'data': [_roomJson()]}),
          200,
        );
      }
      if (request.url.path.endsWith('/ketersediaan')) {
        return http.Response(
          jsonEncode({'data': {'occupiedUnitCodes': ['A1']}}),
          200,
        );
      }
      if (request.url.path.endsWith('/catatan-reservasi')) {
        return http.Response(jsonEncode({'data': {}}), 200);
      }
      throw StateError('Unexpected request: ${request.url}');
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

    await tester.tap(find.text('Ruangan').last);
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('Ruang Individual A'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailRuanganScreen), findsOneWidget);

    await tester.tap(find.text('Pesan Sekarang'));
    await tester.pumpAndSettle();

    expect(find.byType(DetailPesananScreen), findsOneWidget);
    expect(find.byType(LangkahPemesanan), findsOneWidget);
    expect(find.text('A3'), findsOneWidget);

    await _tapVisible(tester, find.text('A3'));
    await tester.pump();
    await _tapVisible(tester, find.text('Lanjutkan'));
    await tester.pumpAndSettle();

    expect(find.byType(TinjauanPesananScreen), findsOneWidget);
  });
}
