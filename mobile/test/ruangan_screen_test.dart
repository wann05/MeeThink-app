import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'package:mobile/models/ruangan.dart';
import 'package:mobile/providers/ruangan_provider.dart';
import 'package:mobile/screens/ruangan/ruangan_screen.dart';
import 'package:mobile/services/api_service.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient(this._handler);

  final Future<http.Response> Function(http.BaseRequest request) _handler;
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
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
  required String id,
  required String name,
  required String status,
  int capacity = 4,
  int price = 50000,
  String categoryId = '1',
  String categoryName = 'Kolaborasi',
  String jenisId = '2',
  String jenisName = 'Study Room',
  List<String> facilities = const ['Free Wi-Fi', 'AC'],
}) {
  return {
    'id': id,
    'name': name,
    'caption': 'Caption $name',
    'description': 'Deskripsi $name',
    'capacity_max': capacity,
    'price_per_hour': price,
    'status': status,
    'category_id': categoryId,
    'category_name': categoryName,
    'jenis_id': jenisId,
    'jenis_name': jenisName,
    'fasilitas': [
      for (var i = 0; i < facilities.length; i++)
        {'id': '${i + 1}', 'name': facilities[i], 'icon': 'wifi'},
    ],
    'photos': [
      {'id': '3', 'url': 'https://example.com/second.jpg', 'position': 2},
      {'id': '1', 'url': 'https://example.com/first.jpg', 'position': 0},
      {'id': '2', 'url': 'https://example.com/third.jpg', 'position': 1},
    ],
    'aturan_penggunaan': [
      {'id': '1', 'aturan': 'Tidak merokok', 'jenis_id': jenisId},
    ],
  };
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  Widget buildScreen({
    required ApiService api,
    required RuanganProvider provider,
    ValueChanged<Ruangan>? onOpen,
  }) {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: api),
        ChangeNotifierProvider<RuanganProvider>.value(value: provider),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: RuanganScreen(onOpen: onOpen ?? (_) {}),
        ),
      ),
    );
  }

  test('maps room API like web and derives bookable state', () {
    final room = Ruangan.fromApi(
      _roomJson(id: '7', name: 'Ruang A', status: 'tidak_tersedia'),
    );

    expect(room.id, '7');
    expect(room.nama, 'Ruang A');
    expect(room.jenisName, 'Study Room');
    expect(room.kapasitasMax, 4);
    expect(room.kapasitasLabel, '4 orang');
    expect(room.harga, 50000);
    expect(room.isBookable, isFalse);
    expect(room.statusLabel, 'Tidak Tersedia');
    expect(room.imageUrl, 'https://example.com/first.jpg');
    expect(room.photos, [
      'https://example.com/first.jpg',
      'https://example.com/third.jpg',
      'https://example.com/second.jpg',
    ]);
    expect(room.fasilitas, ['Free Wi-Fi', 'AC']);
    expect(room.aturanPenggunaan, ['Tidak merokok']);
  });

  test('provider filters client-side and resets', () async {
    final client = _FakeClient((request) async {
      expect(request.url.path, endsWith('/ruangan'));
      return http.Response(
        jsonEncode({
          'data': [
            _roomJson(
              id: '1',
              name: 'Ruang Belajar',
              status: 'tersedia',
              categoryName: 'Belajar',
              capacity: 4,
              facilities: const ['Free Wi-Fi', 'AC'],
            ),
            _roomJson(
              id: '2',
              name: 'Ruang Meeting',
              status: 'dalam_perbaikan',
              categoryId: '2',
              categoryName: 'Meeting',
              capacity: 12,
              price: 120000,
              facilities: const ['Free Wi-Fi', 'Proyektor'],
            ),
          ],
        }),
        200,
      );
    });
    final api = ApiService(client: client);
    final provider = RuanganProvider(api: api);

    await provider.load();

    expect(provider.status, RuanganStatus.ready);
    expect(provider.rooms.map((r) => r.id), ['1', '2']);
    expect(provider.kategoriOptions, ['Semua', 'Belajar', 'Meeting']);
    expect(provider.fasilitasOptions, ['AC', 'Free Wi-Fi', 'Proyektor']);
    expect(provider.kapasitasSliderMax, 30);

    provider.setKategori('Meeting');
    expect(provider.filteredRooms.map((r) => r.id), ['2']);

    provider.setKategori('Semua');
    provider.setKapasitasMax(5);
    expect(provider.filteredRooms.map((r) => r.id), ['1']);

    provider.setKapasitasMax(30);
    provider.toggleFasilitas('Proyektor');
    expect(provider.filteredRooms.map((r) => r.id), ['2']);

    provider.setSearch('belajar');
    expect(provider.filteredRooms, isEmpty);

    expect(provider.hasActiveFilters, isTrue);
    provider.resetFilters();
    expect(provider.hasActiveFilters, isFalse);
    expect(provider.filteredRooms.map((r) => r.id), ['1', '2']);
  });

  testWidgets('renders room list at 360px and forwards tap', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final client = _FakeClient((request) async {
      return http.Response(
        jsonEncode({
          'data': [
            _roomJson(id: '1', name: 'Ruang Individual', status: 'tersedia'),
            _roomJson(
              id: '2',
              name: 'Ruang Workshop',
              status: 'tidak_tersedia',
              capacity: 20,
              price: 200000,
            ),
          ],
        }),
        200,
      );
    });
    final api = ApiService(client: client);
    final provider = RuanganProvider(api: api);
    await provider.load();
    Ruangan? opened;

    await tester.pumpWidget(
      buildScreen(
        api: api,
        provider: provider,
        onOpen: (room) => opened = room,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Ruangan'), findsWidgets);
    expect(find.text('2 ruangan'), findsOneWidget);
    expect(find.text('Ruang Individual'), findsOneWidget);
    expect(find.text('Ruang Workshop'), findsOneWidget);
    expect(find.text('Rp 50.000/jam'), findsOneWidget);
    expect(find.text('Rp 200.000/jam'), findsOneWidget);
    expect(find.text('Tidak Tersedia'), findsOneWidget);
    expect(find.text('4 orang'), findsOneWidget);

    await tester.tap(find.text('Ruang Individual'));
    await tester.pumpAndSettle();
    expect(opened?.id, '1');
  });

  testWidgets('shows error state and retries', (WidgetTester tester) async {
    var attempts = 0;
    final client = _FakeClient((request) async {
      attempts++;
      if (attempts <= 1) {
        return http.Response(jsonEncode({'message': 'Server error'}), 500);
      }
      return http.Response(
        jsonEncode({'data': [_roomJson(id: '1', name: 'Ruang A', status: 'tersedia')]}),
        200,
      );
    });
    final api = ApiService(client: client);
    final provider = RuanganProvider(api: api);
    await provider.load();

    await tester.pumpWidget(buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Server error'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Ruang A'), findsOneWidget);
    expect(client.requestCount, 2);
  });

  testWidgets('shows empty state when no room is available', (
    WidgetTester tester,
  ) async {
    final client = _FakeClient((request) async {
      return http.Response(jsonEncode({'data': []}), 200);
    });
    final api = ApiService(client: client);
    final provider = RuanganProvider(api: api);
    await provider.load();

    await tester.pumpWidget(buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada ruangan'), findsOneWidget);
  });

  testWidgets('no filter match shows reset action', (WidgetTester tester) async {
    final client = _FakeClient((request) async {
      return http.Response(
        jsonEncode({
          'data': [_roomJson(id: '1', name: 'Ruang A', status: 'tersedia')],
        }),
        200,
      );
    });
    final api = ApiService(client: client);
    final provider = RuanganProvider(api: api);
    await provider.load();
    provider.setSearch('xyz');

    await tester.pumpWidget(buildScreen(api: api, provider: provider));
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada ruangan yang cocok'), findsOneWidget);
    await tester.tap(find.text('Reset filter').last);
    await tester.pumpAndSettle();
    expect(find.text('Ruang A'), findsOneWidget);
  });
}
